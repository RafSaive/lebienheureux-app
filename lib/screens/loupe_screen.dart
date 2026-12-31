import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../services/courrier.dart';
import '../services/liens.dart';
import '../services/loupe.dart';
import '../theme.dart';
import '../widgets/ecran.dart';

/// « Arnaque ou pas ? » : la loupe du site, plus les captures d'écran. Une page
/// rangée dans l'app, sans aucun appel au réseau.
class LoupeScreen extends StatefulWidget {
  const LoupeScreen({super.key, this.texte, this.image});

  /// Ce qu'une autre app vient de partager.
  final String? texte;
  final String? image;

  @override
  State<LoupeScreen> createState() => _LoupeScreenState();
}

class _LoupeScreenState extends State<LoupeScreen> {
  static const _page = 'assets/loupe/loupe.html';

  final _web = WebViewController();
  bool _prete = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ouvrir());
  }

  Future<void> _ouvrir() async {
    await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _web.addJavaScriptChannel(
      'Loupe',
      onMessageReceived: (m) => _entendre(m.message),
    );
    // La page ne va nulle part : un lien touché passe par l'app.
    await _web.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (demande) => demande.url.startsWith('file:')
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
      ),
    );
    if (_web.platform case final AndroidWebViewController android) {
      // La taille des caractères du téléphone est déjà comptée dans `echelle`.
      await android.setTextZoom(100);
    }
    await _web.loadFlutterAsset(_page);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prete) unawaited(_teindre());
  }

  // ---- Le fil entre la page et l'app

  Future<void> _entendre(String message) async {
    final demande = jsonDecode(message) as Map<String, Object?>;
    Object? reponse;
    try {
      reponse = switch (demande['quoi']) {
        'pret' => await _accueillir(),
        'coller' => await Loupe.coller(),
        'capture' => await Loupe.choisir(),
        'ouvrir' => await _suivre(demande['url']! as String),
        'partager' => await _partager(
          demande['objet']! as String,
          demande['texte']! as String,
        ),
        'signaler' => await _signaler(demande),
        _ => null,
      };
    } on Object catch (e) {
      debugPrint('La loupe n’a pas pu répondre : $e');
    }
    await _dire('reponse', '${demande['id']}, ${_json(reponse)}');
  }

  Future<bool> _accueillir() async {
    await _teindre();
    if (mounted) setState(() => _prete = true);
    if (widget.image case final chemin?) {
      await _dire('recevoir', _json(await Loupe.image(chemin)));
    } else if (widget.texte case final texte?) {
      await _dire('recevoir', _json({'texte': texte}));
    }
    return true;
  }

  Future<bool> _suivre(String url) async =>
      mounted && await ouvrirLien(context, url, deLui: true);

  Future<bool> _partager(String objet, String texte) async {
    final parametres = ShareParams(subject: objet, text: texte);
    final issue = await SharePlus.instance.share(parametres);
    return issue.status == ShareResultStatus.success;
  }

  /// L'e-mail à Safeonweb, prêt à partir : c'est le lecteur qui l'envoie.
  Future<bool> _signaler(Map<String, Object?> demande) async {
    final messager = ScaffoldMessenger.of(context);
    final a = demande['a']! as String;
    final ouvert = await Courrier.ecrire(
      a: a,
      sujet: demande['objet']! as String,
      texte: demande['texte']! as String,
      piece: await Loupe.piece(demande['image'] as String?),
    );
    if (ouvert) return true;
    await Clipboard.setData(ClipboardData(text: a));
    messager.showSnackBar(
      SnackBar(
        content: Text(
          'Aucune messagerie sur cet appareil. L’adresse $a est copiée.',
        ),
      ),
    );
    return false;
  }

  Future<void> _dire(String quoi, String arguments) async {
    if (mounted) await _web.runJavaScript('loupeApp.$quoi($arguments);');
  }

  /// Un texte venu d'ailleurs ne doit pas pouvoir sortir de sa chaîne.
  static String _json(Object? valeur) =>
      jsonEncode(valeur)
          .replaceAll('\u2028', r'\u2028')
          .replaceAll('\u2029', r'\u2029');

  // ---- Les couleurs et la taille du journal

  Future<void> _teindre() async {
    final encres = context.encres;
    final echelle = MediaQuery.textScalerOf(context).scale(16) / 16;
    await _web.setBackgroundColor(encres.papier);
    await _dire(
      'theme',
      jsonEncode({
        'nuit': encres.nuit,
        'echelle': echelle.clamp(1, 2),
        'encres': {
          'papier': _css(encres.papier),
          'carte': _css(encres.nuit ? encres.papierCreux : Colors.white),
          'encre': _css(encres.titre),
          'doux': _css(encres.encreDoux),
          'pale': _css(encres.encrePale),
          'rouge': _css(encres.rouge),
          'ocre': encres.nuit ? '#e0a526' : '#8a5a00',
          'filet': _css(encres.filet),
        },
      }),
    );
  }

  static String _css(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) => Ecran(
    titre: 'Le Labo',
    // Le papier cache la page tant qu'elle n'a pas pris les encres du jour ou
    // de la nuit : pas d'éclair blanc le soir.
    corps: Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _web),
        if (!_prete)
          ColoredBox(
            color: context.encres.papier,
            child: Center(
              child: Text('La loupe s’ouvre…', style: context.typo.note),
            ),
          ),
      ],
    ),
  );
}
