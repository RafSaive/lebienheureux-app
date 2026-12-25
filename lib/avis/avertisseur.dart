import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import '../models/echeance.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import '../state/reglages.dart';
import 'plan.dart';

/// Les notifications, fabriquées par le téléphone lui-même : aucun serveur,
/// aucun identifiant envoyé à qui que ce soit.
abstract class Avertisseur {
  /// Demande au système le droit de notifier. Faux si le lecteur refuse.
  Future<bool> demander();

  /// Reprogramme tout d'après les réglages. [widgets] : le lecteur a posé un
  /// widget, l'app le tiendra à jour même fermée.
  Future<void> programmer(
    Reglages reglages,
    List<Echeance> aRappeler, {
    bool widgets = false,
  });

  /// Liens touchés dans une notification (`lebienheureux://…`).
  Stream<Uri> get liens;

  /// Le lien de la notification qui a lancé l'app, s'il y en a un.
  Future<Uri?> lienDeLancement();
}

extension Autorisation on Avertisseur {
  /// Demande le droit de notifier. Rend null s'il est accordé, sinon ce qu'il
  /// faut dire au lecteur : un interrupteur ne reste jamais muet.
  Future<String?> obstacle() async {
    try {
      return await demander() ? null : avisRefuses;
    } on Object catch (e) {
      debugPrint('Notifications impossibles à préparer : $e');
      return avisEnPanne;
    }
  }
}

/// Sans effet : tests et plateformes sans notifications.
class AvertisseurMuet implements Avertisseur {
  const AvertisseurMuet();

  @override
  Future<bool> demander() async => true;
  @override
  Future<void> programmer(
    Reglages reglages,
    List<Echeance> aRappeler, {
    bool widgets = false,
  }) async {}
  @override
  Stream<Uri> get liens => const Stream.empty();
  @override
  Future<Uri?> lienDeLancement() async => null;
}

/// Identifiant de la vérification en arrière-plan, déclaré aussi dans
/// `ios/Runner/Info.plist` et `AppDelegate.swift`.
const tacheVerifier = 'be.lebienheureux.lebienheureux.verifier';

class AvertisseurTelephone implements Avertisseur {
  AvertisseurTelephone();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _touches = StreamController<Uri>.broadcast();
  Future<void>? _pret;

  static const _canal = AndroidNotificationDetails(
    'journal',
    'Le journal',
    channelDescription:
        'Réveil de 7 h, échéances, dossiers suivis et failles urgentes, '
        'selon vos choix',
    icon: 'ic_notification',
    color: Color(0xFFA70003),
    category: AndroidNotificationCategory.reminder,
  );
  static const details = NotificationDetails(
    android: _canal,
    iOS: DarwinNotificationDetails(presentSound: false),
  );

  /// Une seule fois, sauf après un échec : le prochain appel réessaie.
  Future<void> _preparer() => _pret ??= _initialiser().onError<Object>((e, s) {
    _pret = null;
    Error.throwWithStackTrace(e, s);
  });

  Future<void> _initialiser() async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      tz.setLocalLocation(tz.getLocation('Europe/Brussels'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // La permission est demandée plus tard, une fois expliquée.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final lien = Uri.tryParse(r.payload ?? '');
        if (lien != null) _touches.add(lien);
      },
    );
  }

  @override
  Stream<Uri> get liens {
    _preparer().ignore();
    return _touches.stream;
  }

  @override
  Future<Uri?> lienDeLancement() async {
    await _preparer();
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d == null || !d.didNotificationLaunchApp) return null;
    return Uri.tryParse(d.notificationResponse?.payload ?? '');
  }

  @override
  Future<bool> demander() async {
    await _preparer();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: false, sound: true) ??
          false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        true;
  }

  @override
  Future<void> programmer(
    Reglages reglages,
    List<Echeance> aRappeler, {
    bool widgets = false,
  }) async {
    await _preparer();
    await _plugin.cancelAllPendingNotifications();
    for (final a in planifier(
      maintenant: DateTime.now(),
      reveil: reglages.avis(Avis.reveil),
      echeances: reglages.avis(Avis.echeances),
      aRappeler: aRappeler,
    )) {
      await _plugin.zonedSchedule(
        id: a.id,
        title: a.titre,
        body: a.texte,
        scheduledDate: tz.TZDateTime(
          tz.local,
          a.quand.year,
          a.quand.month,
          a.quand.day,
          a.quand.hour,
        ),
        notificationDetails: details,
        // À quelques minutes près : pas besoin du droit aux alarmes exactes.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: a.lien,
      );
    }

    if (widgets || _surveille(reglages)) {
      await Workmanager().registerPeriodicTask(
        tacheVerifier,
        tacheVerifier,
        frequency: const Duration(hours: 3),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } else {
      await Workmanager().cancelByUniqueName(tacheVerifier);
    }
  }

  static bool _surveille(Reglages r) =>
      (r.avis(Avis.dossiers) && r.dossiers.isNotEmpty) ||
      (r.avis(Avis.failles) && r.appareils.isNotEmpty);

  /// En arrière-plan : demande au site ses derniers titres, comme le ferait un
  /// navigateur, et décide ici s'il y a de quoi prévenir le lecteur.
  Future<void> verifier(WpApi api, LocalStore store, Reglages reglages) async {
    if (!_surveille(reglages)) return;
    final maintenant = DateTime.now();
    final page = await api.fetchIndex(perPage: 30);

    final json = store.lire('avis');
    final vus = json is Map
        ? (json['vus'] as List? ?? const []).cast<int>().toSet()
        : null;
    final jour = '${maintenant.year}-${maintenant.month}-${maintenant.day}';
    final dernier = json is Map ? json['jour'] as String? : null;

    AvisImmediat? avis;
    // Premier passage : on prend seulement ses repères.
    if (vus != null) {
      avis = choisirAvis(
        maintenant: maintenant,
        nouveaux: [
          for (final a in page.items)
            if (!vus.contains(a.id)) a,
        ],
        reglages: reglages,
        dossiers: {for (final c in store.loadCategories()) c.id: c.name},
        // Le Réveil compte pour la notification du jour.
        dejaUnAujourdhui: dernier == jour || reglages.avis(Avis.reveil),
      );
    }
    if (avis != null) {
      await _preparer();
      await _plugin.show(
        id: avis.id,
        title: avis.titre,
        body: avis.texte,
        notificationDetails: details,
        payload: 'lebienheureux://article/${avis.article.id}',
      );
    }
    // La nuit, rien n'est marqué comme vu : ce sera regardé après 7 h.
    if (maintenant.hour >= 22 || maintenant.hour < 7) return;
    await store.ecrire('avis', {
      'vus': [for (final a in page.items) a.id],
      'jour': avis != null ? jour : dernier,
    });
  }
}

/// Le dossier où l'app range ses listes d'articles.
Future<Directory> dossierDeLApp() async {
  final d = Directory(
    '${(await getApplicationSupportDirectory()).path}/journal',
  );
  if (!d.existsSync()) d.createSync(recursive: true);
  return d;
}
