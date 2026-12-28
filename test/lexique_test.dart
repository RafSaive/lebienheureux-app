import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lebienheureux/ecoute/code_a_dire.dart';
import 'package:lebienheureux/ecoute/respiration.dart';
import 'package:lebienheureux/ecoute/texte_a_dire.dart';
import 'package:lebienheureux/ecoute/texte_dit.dart';
import 'package:lebienheureux/models/appareils.dart';
import 'package:lebienheureux/models/echeance.dart';
import 'package:lebienheureux/services/lexique.dart';
import 'package:lebienheureux/util/html_text.dart';

import 'fixtures.dart';

void main() {
  final lexique = lexiqueDuJournal();

  int soulignes(String html) => 'class="mot"'.allMatches(html).length;

  group('le lexique', () {
    test('ne souligne que la première apparition', () {
      final html = lexique.souligner(
        '<p>Un VPN cache l’adresse IP. Ce VPN est payant.</p><p>VPN.</p>',
      );
      expect('>VPN</a>'.allMatches(html), hasLength(1));
      expect(html, contains('>adresse IP</a>'));
    });

    test('laisse tranquilles titres, liens, sources et tableaux', () {
      const html =
          '<h3>Le VPN</h3>'
          '<p><a href="https://exemple.be">un VPN</a></p>'
          '<p><em>Sources : le VPN de test</em></p>'
          '<table><tr><td><p>VPN</p></td></tr></table>';
      expect(lexique.souligner(html), html);
    });

    test('ne coupe pas un mot en deux', () {
      const html = '<p>Un VPNiste, un super-VPN et la 5Go.</p>';
      expect(lexique.souligner(html), html);
    });

    test('s’arrête à sept mots par article', () {
      final tous = lexique.mots.take(20).map((m) => m.mot).join('. ');
      expect(
        soulignes(lexique.souligner('<p>$tous.</p><p>$tous.</p>')),
        Lexique.maxParArticle,
      );
    });

    test('retrouve chaque mot depuis le lien qu’il pose', () {
      for (final m in lexique.mots) {
        final html = lexique.souligner('<p>${m.mot}</p>');
        final lien = RegExp('href="mot:([^"]+)"').firstMatch(html);
        expect(lien, isNotNull, reason: m.mot);
        expect(
          lexique.chercher(Uri.decodeComponent(lien!.group(1)!))?.mot,
          m.mot,
        );
      }
    });

    test('chaque explication est courte et finit par un point', () {
      for (final m in lexique.mots) {
        expect(m.sens.trim(), matches(RegExp(r'[.!?»]$')), reason: m.mot);
        expect(m.sens.length, lessThanOrEqualTo(260), reason: m.mot);
      }
      final noms = [
        for (final m in lexique.mots) ...{
          for (final f in [m.mot, ...m.formes]) f.toLowerCase(),
        },
      ];
      expect(noms.toSet(), hasLength(noms.length), reason: 'forme en double');
    });
  });

  test('les échéances livrées avec l’app se lisent toutes', () {
    final brut = jsonDecode(
      File('assets/donnees/echeances.json').readAsStringSync(),
    ) as List;
    final connus = {for (final a in appareils) a.id};
    final ids = <String>{};
    for (final j in brut.cast<Map<String, dynamic>>()) {
      final e = Echeance.fromJson(j)!;
      expect(ids.add(e.id), isTrue, reason: '${e.id} en double');
      expect(connus, containsAll(j['appareils'] as List), reason: e.id);
      expect(j['lien'], startsWith('https://lebienheureux.be/'));
    }
  });

  test('une pause sépare la version du nom qui suit', () {
    const voix = TexteADire();
    expect(voix.dire('GPT-6.3 Astra lit'), 'GPT-6 point 3, Astra lit');
    expect(voix.dire('iOS 27.3.1 Bêta'), 'iOS 27 point 3 point 1, Bêta');
    expect(voix.dire('Windows 11 Pro'), 'Windows 11 Pro');
    expect(
      voix.dire('2.5 Go et 2.5 Gb/s'),
      '2 point 5 gigaoctets et 2 point 5 gigabits par seconde',
    );
  });

  test('un numéro de faille ne se dit pas, la phrase reste debout', () {
    const cas = {
      'La faille CVE-2026-58882 fait planter Android.':
          'La faille fait planter Android.',
      'Trouvée après coup, CVE-2026-105519 vise les sites.':
          'Trouvée après coup, cette faille vise les sites.',
      'CVE\u20112026\u2011143532 touche Linux.': 'Cette faille touche Linux.',
      'CVE-2026-1001 et CVE-2026-1002 touchent Linux.':
          'Ces failles touchent Linux.',
      'CVE-2026-1001, une faille critique, touche Linux.':
          'Une faille critique touche Linux.',
      'Les failles CVE-2026-1001 et CVE-2026-1002 sont corrigées.':
          'Les failles sont corrigées.',
      'Il existe un correctif pour CVE-2026-1001, CVE-2026-1002 et '
              'CVE-2026-1003.':
          'Il existe un correctif pour ces failles.',
      'Un correctif de CVE-2026-1001 est sorti.':
          'Un correctif de cette faille est sorti.',
      'La CVE-2026-1001 est critique.': 'La faille est critique.',
      'Une faille critique (9,3 sur 10, CVE-2026-155101) permet tout.':
          'Une faille critique (9,3 sur 10) permet tout.',
      'Une faille (CVE-2026-1001 et CVE-2026-1002) permet tout.':
          'Une faille permet tout.',
      'Elle est ouverte (CVE-2026-1001, notée 10).':
          'Elle est ouverte (notée 10).',
      'La brèche, suivie sous le numéro CVE-2026-1001, est bouchée.':
          'La brèche est bouchée.',
      'Une faille, CVE-2026-1001, est ouverte.': 'Une faille est ouverte.',
      'Deux trous\u00a0: MobileBackup, CVE-2026-1001, WebKit, CVE-2026-1002.':
          'Deux trous : MobileBackup, WebKit.',
    };
    for (final MapEntry(:key, :value) in cas.entries) {
      expect(TexteDit.phrase(key), value);
    }
  });

  test('un chemin de réglages se suit étape par étape', () {
    for (final chemin in [
      'Réglages > Général > Mise à jour logicielle.',
      'Réglages, Général, Mise à jour logicielle.',
      'Réglages, puis Général, puis Mise à jour logicielle.',
    ]) {
      expect(
        TexteDit.phrase('Ouvrez $chemin'),
        'Ouvrez Réglages, puis Général, puis Mise à jour logicielle.',
      );
    }
    const phrase = 'Dans les Réglages, Apple ajoute un bouton.';
    expect(TexteDit.phrase(phrase), phrase);
  });

  test('de vrais articles se disent comme par Julie', () {
    const voix = TexteADire();
    final cas = (jsonDecode(
      File('test/texte_dit.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    for (final c in cas) {
      final entier = c['html'] is Map ? c['html'] as Map : null;
      final lus = voix.morceaux(
        article(
          1,
          titre: decodeEntities(entier?['title'] as String? ?? 'Titre'),
          chapo: htmlToPlainText(entier?['excerpt'] as String? ?? ''),
          contenu: entier == null ? c['html'] as String : '<p>Suite.</p>',
        ),
      );
      final attendus = entier == null
          ? ['Titre.', c['dit'] as String]
          : [...(c['dit'] as List).cast<String>(), 'Suite.'];
      expect(
        lus.join(' '),
        attendus
            .map((t) => voix.dire(t.replaceAll("'", '’')))
            .map(
              (t) => t.isEmpty || '.!?…'.contains(t[t.length - 1]) ? t : '$t.',
            )
            .join(' ')
            .trim(),
        reason: c['regle'] as String,
      );
    }
  });

  test('un numéro de fabrication se détache', () {
    const voix = TexteADire();
    expect(
      voix.dire('La version 12.4.3-4052 corrige'),
      'La version 12 point 4 point 3, 4052 corrige',
    );
  });

  test('commandes et adresses à rallonge, comme chez Estelle', () {
    final cas = (jsonDecode(
      File('test/code_a_dire.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    for (final c in cas) {
      final texte = c['texte'] as String?;
      expect(
        texte == null
            ? CodeADire.remplacer(c['html'] as String)
            : CodeADire.adresses(texte),
        c['dit'],
      );
    }
  });

  test('une unité se dit après un nombre, et s’accorde', () {
    const voix = TexteADire();
    expect(
      voix.dire('1 To, 2 To, 0,3 m², 1,5 Gb/s et 162 km'),
      '1 téraoctet, 2 téraoctets, 0,3 mètre carré, 1,5 gigabit par seconde '
      'et 162 kilomètres',
    );
    expect(
      voix.dire('Microsoft To Do, 70mm'),
      'Microsoft To Do, 70 millimètres',
    );
    expect(voix.dire('2.1 Go'), '2 point 1 gigaoctets');
  });

  test('les longues phrases respirent, comme chez Estelle', () {
    final cas = (jsonDecode(
      File('test/respiration.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    for (final c in cas) {
      expect(Respiration.respirer(c['ecrit'] as String), c['dit']);
    }
  });

  test('la prononciation prend l’expression longue avant la courte', () {
    final mots = (jsonDecode(
      File('assets/donnees/prononciation.json').readAsStringSync(),
    ) as Map).cast<String, String>();
    final voix = TexteADire(prononciation: mots);
    expect(
      voix.dire('GTA VI et GTA V sur PS5'),
      'GTA six et GTA cinq sur PS cinq',
    );
    expect(
      voix.dire('Transférez à suspect@safeonweb.be'),
      'Transférez à suspect, arobase, safe on web point bé eux',
    );
    expect(
      voix.dire('Sur cardstop.be, MyGov.be et lebienheureux.be/une.'),
      'Sur cardstop point bé eux, MaïGov point bé eux et le bien heureux point '
      'bé eux, barre oblique, une.',
    );
    // En Belgique, le « x » de Bruxelles se dit « ss ».
    expect(
      voix.dire('À Bruxelles-Midi, les bruxelloises et bruxelles.be'),
      'À Brusselle-Midi, les brusselloises et brusselle point bé eux',
    );
    expect(voix.dire('Voir europa.eu.'), 'Voir europa point eux u.');
    expect(voix.dire('Safeonweb et itsme'), 'Safe on web et itsmi');
    expect(voix.dire('Un disque NVMe.'), 'Un disque N V M E.');
    expect(
      voix.dire('La sonde Voyager 1, 30 km² à voyager'),
      'La sonde Voyageur 1, 30 kilomètres carrés à voyager',
    );
    expect(
      voix.dire('Les géants du nuage, iCloud, et un nuage de pluie'),
      'Les géants du claoude, Aïe claoude, et un nuage de pluie',
    );
    expect(voix.dire('macOS 27 et iOS'), 'mac O S 27 et i O S');
    expect(voix.dire('vCenter, ESX et ESXi'), 'vé centeur, E S X et E S X i');
    // Collés, ces deux mots s'entendent « Australie ».
    expect(
      voix.dire('GPT-6.3 Astra «\u00a0lit\u00a0» un vinyle'),
      'GPT-6 point 3, Astra : lit un vinyle',
    );
    // Dit à l'anglaise, et non comme un verbe.
    expect(voix.dire('Le toner, des toners'), 'Le tonère, des tonères');
  });
}
