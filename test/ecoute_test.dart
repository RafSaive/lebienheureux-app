import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/ecoute/ecoute_controller.dart';
import 'package:lebienheureux/ecoute/enregistrements.dart';
import 'package:lebienheureux/ecoute/moteur_telephone.dart';
import 'package:lebienheureux/ecoute/moteur_vocal.dart';
import 'package:lebienheureux/ecoute/texte_a_dire.dart';
import 'package:lebienheureux/services/wp_api.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('Le texte à dire', () {
    const texte = TexteADire(prononciation: {'OVH': 'O V H'});

    test('les chiffres se disent comme à la radio', () {
      expect(
        texte.dire('iOS 27.3.1 sort à 19 h 30'),
        'iOS 27 point 3 point 1 '
        'sort à 19 heures 30',
      );
      expect(texte.dire('Coupure dès 21h.'), 'Coupure dès 21 heures.');
      expect(
        texte.dire('292\u00a0000 clients, 4,99\u00a0€, 12\u00a0%'),
        '292000 clients, 4,99 euros, 12 pour cent',
      );
      expect(
        texte.dire('Appelez le 078 170 170.'),
        'Appelez le 0 7 8, 1 7 0, 1 7 0.',
      );
    });

    test('les sigles suivent la liste de prononciation, en entier', () {
      expect(texte.dire('Chez OVH, OVHcloud'), 'Chez O V H, OVHcloud');
    });

    test('ni sources, ni légendes, ni renvois, ni tableau', () {
      final a = article(
        1,
        titre: 'Une panne',
        contenu:
            '<p>Le réseau tombe (on en avait parlé\u00a0: <a href="x">la '
            'panne de mai</a>). Il revient.</p>'
            '<figure class="wp-block-image"><img src="a.jpg">'
            '<figcaption>© Quelqu’un</figcaption></figure>'
            '<h3>Que faire</h3>'
            '<ul><li>attendre\u00a0;</li></ul>'
            '<figure class="wp-block-table"><table><tr><td>42</td></tr></table>'
            '<figcaption>Les prix par opérateur</figcaption></figure>'
            '<p><em>Sources\u00a0: <a href="y">Le Soir</a></em></p>',
      );
      expect(texte.morceaux(a), [
        'Une panne.',
        'Le réseau tombe. Il revient.',
        'Que faire.',
        'attendre.',
      ]);
    });

    test('un tableau, un encadré : rien, ni ce qui les annonce', () {
      const tableau =
          '<!-- oral: Janvier pour les S22. -->\n'
          '<figure class="wp-block-table"><table><tr><td>42</td></tr></table>'
          '<figcaption>Une légende</figcaption></figure>';
      const encadre =
          '<aside class="wp-block-group repere"><p><strong>Repère</strong></p>'
          '<p>42 % des cas.</p></aside>';
      List<String> lus(String contenu) =>
          texte.morceaux(article(1, contenu: contenu)).skip(1).toList();

      expect(
        lus(
          '<p>La clé existe en deux tailles. Voici les prix\u00a0:</p>'
          '$tableau<p>Prix TTC relevés le 3 décembre. Elle se vend bien.</p>'
          '$encadre<h3>L’avis du Bien Heureux</h3><p>À prendre.</p>',
        ),
        [
          'La clé existe en deux tailles.',
          'Elle se vend bien.',
          'L’avis du Bien Heureux.',
          'À prendre.',
        ],
      );
      // Un intertitre qui n'a plus rien sous lui saute aussi.
      expect(lus('<h3>Les prix</h3>$tableau<h3>La suite</h3><p>Rien.</p>'), [
        'La suite.',
        'Rien.',
      ]);
      expect(lus('<h3>Les prix</h3>$tableau<p>Ils montent.</p>'), [
        'Les prix.',
        'Ils montent.',
      ]);
    });

    test('le chapô ne se dit que dans le bric-à-brac', () {
      List<String> lus(String titre, String contenu) => texte.morceaux(
        article(1, titre: titre, chapo: 'Le chapô.', contenu: contenu),
      );
      expect(lus('Une panne', '<p>Rien.</p>'), ['Une panne.', 'Rien.']);
      expect(lus('Le bric-à-brac du 27', '<p>Rien.</p>'), [
        'Le bric-à-brac du 27.',
        'Le chapô.',
        'Rien.',
      ]);
      // Le texte n'est pas encore arrivé : mieux vaut le chapô que le silence.
      expect(lus('Une panne', ''), ['Une panne.', 'Le chapô.']);
    });

    test('ni encadré replié, ni simple renvoi, ni image à commenter', () {
      final a = article(
        1,
        contenu:
            '<p>Un début.</p>'
            '<details class="lbn-curieux"><summary>Pour les curieux</summary>'
            '<p>Le calcul.</p></details>'
            '<p>Nous avons comparé\u00a0: <a href="https://lebienheureux.be/x/">'
            'vos FLAC au salon</a>.</p>'
            '<p>Chaque image montre les sons. Le grave domine. Le schéma '
            'ci-dessous l’explique.</p>'
            '<p>Apple parle d’un risque (<a href="https://x.be">note '
            'd’Apple</a>, CVE-2026-114015). Voilà.</p>'
            '<p><a href="https://lebienheureux.be/y/">La pompe en panne</a> a '
            'une remplaçante.</p>',
      );
      expect(texte.morceaux(a).skip(1), [
        'Un début.',
        'Le grave domine.',
        'Apple parle d’un risque. Voilà.',
        'La pompe en panne a une remplaçante.',
      ]);
    });

    test('« En bref » ne se lit pas, où qu’il soit', () {
      const puces =
          '<ul class="wp-block-list"><li>Tout redire.</li></ul>'
          '<p><em>Sources\u00a0: <a href="y">Le Soir</a></em></p>';
      List<String> lus(String contenu) =>
          texte.morceaux(article(1, contenu: contenu)).skip(1).toList();

      for (final titre in [
        '<h3 class="wp-block-heading">En bref</h3>',
        '<h2>📌 <strong>En\u00a0bref\u00a0:</strong></h2>',
        '<h3>En&nbsp;bref</h3>',
      ]) {
        expect(lus('<p>Une panne.</p>$titre$puces'), ['Une panne.']);
        expect(lus('$titre$puces<h3>La suite</h3><p>Une panne.</p>'), [
          'La suite.',
          'Une panne.',
        ]);
      }
      // Un vrai intertitre qui commence pareil se lit.
      expect(lus('<h3>En bref, rien ne change</h3><p>Une panne.</p>'), [
        'En bref, rien ne change.',
        'Une panne.',
      ]);
    });

    test('un long paragraphe se coupe aux fins de phrase', () {
      final phrase = 'Voici ${'encore ' * 25}une phrase.';
      final morceaux = texte.morceaux(
        article(1, contenu: '<p>${List.filled(6, phrase).join(' ')}</p>'),
      );
      expect(morceaux.length, greaterThan(2));
      for (final m in morceaux.skip(1)) {
        expect(m, endsWith('.'));
        expect(m.length, lessThanOrEqualTo(TexteADire.maxMorceau));
      }
    });
  });

  group('L’écoute', () {
    late LecteurFactice lecteur;
    late MoteurFactice moteur;
    late Reglages reglages;

    setUp(() async {
      lecteur = LecteurFactice();
      moteur = MoteurFactice();
      SharedPreferences.setMockInitialValues({});
      reglages = Reglages(await SharedPreferences.getInstance());
    });

    var heure = DateTime(2026, 12, 24, 8);
    final compte = <String>[];

    EcouteController creer({
      List<Map<String, dynamic>> media = const [],
      MoteurFactice? voix,
      bool liaisons = false,
    }) {
      if (liaisons) lecteur.sons.addAll(TexteADire.liaisons);
      heure = DateTime(2026, 12, 24, 8);
      compte.clear();
      final c = EcouteController(
        moteur: voix ?? moteur,
        lecteur: lecteur,
        reglages: reglages,
        dossier: () async => Directory.systemTemp.createTemp('ecoute'),
        enregistrements: Enregistrements(
          WpApi(client: fakeWordPress(const [[]], media: media)),
        ),
        maintenant: () => heure,
        liaisons: liaisons,
        surEcoute: (a, voix) =>
            compte.add('${a.id} ${voix?.nom ?? 'téléphone'}'),
        surFin: (a, temps, terminee, _) => compte.add(
          '${a.id} ${temps.inSeconds} s${terminee ? ', fini' : ''}',
        ),
      );
      addTearDown(c.dispose);
      return c;
    }

    Map<String, dynamic> media(
      int articleId, {
      int edits = 0,
      String voix = 'Julie, Qwen3-TTS (Apache 2.0)',
    }) => {
      'post': articleId,
      'source_url': 'https://lebienheureux.be/audio/$articleId.m4a',
      'description': {
        'rendered':
            '<p>Texte lu\u00a0: version du 2026-12-24T17:15:55, $edits EDIT. '
            'Voix de synthèse\u00a0: $voix.</p>',
      },
      'media_details': {'length': 180},
    };

    void passer(int secondes) => heure = heure.add(Duration(seconds: secondes));

    test('chaque écoute dit combien elle a duré, silences à part', () async {
      final c = creer(media: [media(1), media(2), media(3)], liaisons: true);
      await c.ecouter([article(1), article(2), article(3)]);
      lecteur.finir(); // « Bonjour »
      await pumpEventQueue();
      passer(60);
      await c.pause();
      passer(600);
      await c.reprendre();
      passer(30);
      lecteur.finir();
      expect(compte, ['1 Julie', '1 90 s, fini', '2 Julie']);

      passer(20);
      await c.suivant();
      expect(compte.skip(3), ['2 20 s', '3 Julie']);
      passer(10);
      await c.arreter();
      expect(compte.last, '3 10 s');
      expect(compte, hasLength(6));
    });

    test('la dernière écoute va au bout elle aussi', () async {
      final c = creer(media: [media(1)]);
      await c.ecouter([article(1)]);
      passer(45);
      lecteur.finir();
      await pumpEventQueue();
      expect(c.active, isFalse);
      expect(compte, ['1 Julie', '1 45 s, fini']);
    });

    test(
      'deux articles enregistrés : la voix du journal, liaisons comprises',
      () async {
        final c = creer(media: [media(1), media(2)], liaisons: true);
        await c.ecouter([article(1), article(2)]);

        expect(c.enLecture, isTrue);
        expect(c.voixDuJournal, isTrue);
        expect(moteur.dits, isEmpty);
        lecteur.finir();
        await pumpEventQueue();
        expect(lecteur.joues, [
          'assets/voix/julie-bonjour.m4a',
          'https://lebienheureux.be/audio/1.m4a',
          'https://lebienheureux.be/audio/2.m4a',
          'assets/voix/julie-fin.m4a',
        ]);
        lecteur.finir();
        expect(c.article?.id, 2);
        lecteur
          ..finir()
          ..finir();
        await pumpEventQueue();
        expect(c.active, isFalse);
      },
    );

    test('sans Julie, « Écouter » lit quand même', () async {
      final c = creer();
      await c.ecouter([article(1, titre: 'Bonjour')]);
      expect(c.proposition, isNull);
      expect(c.enLecture, isTrue);
      expect(c.voixDuJournal, isFalse);
      expect(moteur.dits, ['Bonjour.', 'Contenu.']);
    });

    test('réglage éteint : le téléphone attend un oui', () async {
      await reglages.setVoixSecours(false);
      final c = creer();
      await c.ecouter([article(1, titre: 'Bonjour')]);
      expect(c.active, isFalse);
      expect(c.proposition, 'Julie n’a pas encore lu cet article.');
      expect(moteur.dits, isEmpty);

      await c.avecLeTelephone();
      expect(c.proposition, isNull);
      expect(c.enLecture, isTrue);
      expect(c.voixDuJournal, isFalse);
      expect(moteur.dits, ['Bonjour.', 'Contenu.']);
    });

    test('un EDIT, puis une nouvelle lecture : pas besoin de rouvrir l’app', () async {
      await reglages.setVoixSecours(false);
      final corrige = article(
        1,
        contenu:
            '<p><strong>EDIT 1 · 24 déc. à 18:00</strong> : une précision.</p>'
            '<p>Contenu.</p>',
      );
      final surLeSite = [media(1)];
      final c = creer(media: surLeSite);
      await c.ecouter([corrige]);
      expect(c.proposition, isNotNull);
      surLeSite.insert(0, media(1, edits: 1));
      await c.ecouter([corrige]);
      expect(c.voixDuJournal, isTrue);
    });

    test('une lecture refaite s’entend sans rouvrir l’app', () async {
      final surLeSite = [media(1)];
      var heure = DateTime(2026, 12, 25, 3);
      final voix = Enregistrements(
        WpApi(client: fakeWordPress(const [[]], media: surLeSite)),
        maintenant: () => heure,
      );
      final a = article(1);
      final avant = (await voix.pour([a]))[1]!.url;
      surLeSite.insert(0, {
        ...media(1),
        'source_url': 'https://lebienheureux.be/audio/1-bis.m4a',
      });
      expect((await voix.pour([a]))[1]!.url, avant);
      heure = heure.add(const Duration(minutes: 11));
      expect((await voix.pour([a]))[1]!.url, endsWith('1-bis.m4a'));
    });

    test('une pause mêle les deux voix sans rien laisser de côté', () async {
      final c = creer(media: [media(1)]);
      await c.ecouter([article(1), article(2)]);
      expect(c.file.map((a) => a.id), [1, 2]);
      expect(c.proposition, isNull);
      expect(c.voixDuJournal, isTrue);
    });

    test(
      'une édition toute enregistrée se lit avec la voix du journal',
      () async {
        final c = creer(media: [media(1), media(2)]);
        await c.ecouter([article(1), article(2)]);
        expect(c.enLecture, isTrue);
        expect(c.voixDuJournal, isTrue);
        expect(moteur.dits, isEmpty);
        expect(lecteur.joues, [
          'https://lebienheureux.be/audio/1.m4a',
          'https://lebienheureux.be/audio/2.m4a',
        ]);
      },
    );

    test('le nom et le crédit suivent l’enregistrement', () async {
      final c = creer(
        media: [
          media(1),
          media(2, voix: 'Estelle'),
        ],
      );
      await c.ecouter([article(1), article(2)]);
      expect(c.voix, VoixDuJournal.julie);
      expect(c.voix?.credit, contains('Qwen3-TTS, Apache 2.0'));
      await c.suivant();
      expect(c.voix, VoixDuJournal.estelle);
      expect(c.voix?.credit, contains('Kyutai'));
      expect(compte.where((l) => !l.contains(' s')), ['1 Julie', '2 Estelle']);
      lecteur.tomberEnPanne();
      await pumpEventQueue();
      expect(c.voix, isNull);
    });

    test('dans une pause, Julie lit ce qu’elle a déjà lu', () async {
      await reglages.setVoixSecours(false);
      final pause = [article(1), article(2), article(3)];
      final c = creer(media: [media(2), media(3)]);
      await c.ecouter(pause);
      expect(c.enLecture, isTrue);
      expect(c.file.map((a) => a.id), [2, 3]);
      expect(c.article?.id, 2);
      expect(c.absents, 1);
      expect(moteur.dits, isEmpty);

      // L'article touché du doigt, et pas le suivant.
      await c.ecouter(pause, choisi: true);
      expect(c.active, isFalse);
      expect(c.proposition, isNotNull);
      await c.ecouter(pause, depuis: 2, choisi: true);
      expect(c.article?.id, 3);
    });

    test('sans réseau, l’app ne dit pas que Julie n’a pas lu', () async {
      await reglages.setVoixSecours(false);
      final c = EcouteController(
        moteur: moteur,
        lecteur: lecteur,
        reglages: reglages,
        dossier: () async => Directory.systemTemp.createTemp('ecoute'),
        enregistrements: Enregistrements(
          WpApi(
            client: MockClient((_) async => throw const SocketException('x')),
          ),
        ),
      );
      addTearDown(c.dispose);
      await c.ecouter([article(1)]);
      expect(c.proposition, startsWith('Sans réseau'));
    });

    test('un EDIT paru depuis : le téléphone lit le texte à jour', () async {
      final corrige = article(
        1,
        contenu:
            '<p><strong>EDIT 1 · 24 déc. à 18:00</strong> : une précision.</p>'
            '<p>Contenu.</p>',
      );
      final c = creer(media: [media(1)]);
      await c.ecouter([corrige]);
      expect(c.voixDuJournal, isFalse);
      expect(
        moteur.dits.join(' '),
        contains('Mise à jour du 24 décembre à 18 heures. Une précision.'),
      );

      final relu = creer(media: [media(1, edits: 1)]);
      await relu.ecouter([corrige]);
      expect(relu.voixDuJournal, isTrue);
    });

    test(
      'réseau coupé pendant l’écoute : le téléphone propose le relais',
      () async {
        await reglages.setVoixSecours(false);
        final c = creer(media: [media(1)]);
        await c.ecouter([article(1)]);
        lecteur.tomberEnPanne();
        await pumpEventQueue();
        expect(c.active, isFalse);
        expect(c.proposition, contains('réseau'));

        await reglages.setVoixSecours(true);
        await c.ecouter([article(1)]);
        lecteur.tomberEnPanne();
        await pumpEventQueue();
        expect(c.enLecture, isTrue);
        expect(c.voixDuJournal, isFalse);
        expect(moteur.dits, isNotEmpty);
      },
    );

    test('aucune voix du tout : l’app le dit', () async {
      await reglages.setVoixSecours(true);
      final c = creer(voix: MoteurFactice(disponible: false));
      await c.ecouter([article(1)]);
      expect(c.active, isFalse);
      expect(c.erreur, contains('Aucune voix française'));
    });

    test('une voix manque : on lit au moins ce que Julie a lu', () async {
      final c = creer(
        media: [media(1)],
        voix: MoteurFactice(disponible: false),
      );
      await c.ecouter([article(1), article(2)]);
      expect(c.enLecture, isTrue);
      expect(c.file.map((a) => a.id), [1]);
      expect(c.absents, 1);
      expect(c.erreur, isNull);
    });

    test(
      'Julie tombe, sans voix de secours : on reprend où elle était',
      () async {
        final c = creer(
          media: [media(1), media(2)],
          voix: MoteurFactice(disponible: false),
          liaisons: true,
        );
        await c.ecouter([article(1), article(2)]);
        lecteur
          ..finir()
          ..finir()
          ..position = const Duration(seconds: 42)
          ..tomberEnPanne()
          ..tomberEnPanne();
        await pumpEventQueue();
        expect(c.active, isFalse);
        expect(lecteur.joue, isFalse);
        expect(c.erreur, 'Le réseau a lâché, Julie s’est arrêtée.');
        expect(c.peutReessayer, isTrue);

        await c.reessayer();
        expect(c.enLecture, isTrue);
        expect(c.erreur, isNull);
        expect(c.peutReessayer, isFalse);
        expect(c.article?.id, 2);
        expect(lecteur.joues.first, endsWith('/2.m4a'));
        expect(lecteur.position, const Duration(seconds: 42));
        await c.precedent();
        expect(c.article?.id, 1);
        expect(lecteur.position, Duration.zero);
      },
    );

    test('la voix du téléphone tombe : l’écoute s’arrête et le dit', () async {
      final c = creer();
      await c.ecouter([article(1)]);
      lecteur.tomberEnPanne();
      await pumpEventQueue();
      expect(c.active, isFalse);
      expect(lecteur.joue, isFalse);
      expect(c.erreur, 'La lecture s’est interrompue.');
      await c.reessayer();
      expect(c.enLecture, isTrue);
    });

    test('un appel coupe le son, la lecture reprend où elle était', () async {
      final c = creer(media: [media(1)]);
      await c.ecouter([article(1)]);
      lecteur.couper();
      expect(c.etat, EtatEcoute.pause);
      await c.reprendre();
      expect(c.enLecture, isTrue);
      expect(lecteur.joue, isTrue);
    });

    test('arrêt à la fin de l’article, vitesse gardée', () async {
      final c = creer(media: [media(1), media(2)], liaisons: true);
      await c.setVitesse(1.3);
      await c.ecouter([article(1), article(2)]);
      expect(lecteur.vitesseDemandee, 1.3);
      c.programmerArret(finArticle: true);
      lecteur.finir();
      await pumpEventQueue();
      lecteur.finir();
      expect(c.etat, EtatEcoute.pause);
      expect(c.article?.id, 2);
    });
  });

  group('La voix du téléphone', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory dossier;
    setUp(() => dossier = Directory.systemTemp.createTempSync('voix'));
    tearDown(() => dossier.deleteSync(recursive: true));

    /// Un téléphone à deux voix. [parle] dit ce que fait chacune.
    List<String> telephone(Future<void> Function(String voix) parle) {
      final essais = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MoteurTelephone.canal, (appel) async {
            switch (appel.method) {
              case 'voix':
                return [
                  for (final (id, qualite) in [('base', 0), ('premium', 2)])
                    {
                      'id': id,
                      'nom': id,
                      'langue': 'fr-FR',
                      'qualite': qualite,
                    },
                ];
              case 'dire':
                final a = appel.arguments as Map;
                essais.add(a['voix'] as String);
                await parle(a['voix'] as String);
                File(a['chemin'] as String).writeAsStringSync('son');
            }
            return null;
          });
      return essais;
    }

    Future<String> dire(MoteurTelephone m, String nom) =>
        m.dire('Bonjour.', dossier: dossier.path, nom: nom);

    test(
      'une voix muette laisse la place à la suivante, pour de bon',
      () async {
        final essais = telephone(
          (voix) =>
              voix == 'premium' ? Completer<void>().future : Future.value(),
        );
        final m = MoteurTelephone(patience: const Duration(milliseconds: 20));
        expect(await m.preparer(), isTrue);
        expect(m.voix!.id, 'premium');
        expect(File(await dire(m, 'un')).existsSync(), isTrue);
        expect(m.voix!.id, 'base');
        await dire(m, 'deux');
        expect(essais, ['premium', 'base', 'base']);
      },
    );

    test('aucune voix ne parle : l’attente s’arrête et l’app le dit', () async {
      telephone((_) => throw PlatformException(code: 'synthese'));
      final m = MoteurTelephone();
      await m.preparer();
      await expectLater(dire(m, 'un'), throwsA(isA<VoixIndisponible>()));
    });

    test('un arrêt demandé n’essaie pas les autres voix', () async {
      final coupee = Completer<void>();
      final essais = telephone((_) => coupee.future);
      final m = MoteurTelephone();
      await m.preparer();
      final attente = expectLater(
        dire(m, 'un'),
        throwsA(isA<VoixIndisponible>()),
      );
      await m.arreter();
      coupee.completeError(PlatformException(code: 'synthese'));
      await attente;
      expect(essais, ['premium']);
    });
  });

  test('les phrases de liaison sont dans l’app', () {
    for (final f in TexteADire.liaisons) {
      expect(File(f).existsSync(), isTrue, reason: f);
    }
  });
}
