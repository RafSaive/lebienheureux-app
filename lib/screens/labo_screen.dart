import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';

import '../services/compteur.dart';
import '../services/liens.dart';
import '../theme.dart';
import '../util/nettoyeur.dart';
import '../util/photo_sans_lieu.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import 'loupe_screen.dart';

enum OutilLabo { loupe, lien, qr, photo }

/// Ouvre un outil du Labo, avec ce qu'une autre app vient de partager.
void ouvrirLabo(
  BuildContext context,
  OutilLabo outil, {
  String? texte,
  String? image,
}) {
  // L'outil, jamais ce qu'on lui donne.
  context.read<Compteur>().ecran('labo/${outil.name}');
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => switch (outil) {
        OutilLabo.loupe => LoupeScreen(texte: texte, image: image),
        OutilLabo.lien => LienScreen(texte: texte),
        OutilLabo.qr => const QrScreen(),
        OutilLabo.photo => PhotoScreen(chemin: image),
      },
    ),
  );
}

/// Le nettoyeur de liens : où il mène, et ce qu'il transportait.
class LienScreen extends StatefulWidget {
  const LienScreen({super.key, this.texte});

  final String? texte;

  @override
  State<LienScreen> createState() => _LienScreenState();
}

class _LienScreenState extends State<LienScreen> {
  late final _champ = TextEditingController(text: widget.texte);
  late LienNettoye? _lien = nettoyerLien(_champ.text);

  /// Le champ change de page quand on déplie : il garde son curseur.
  final _saisie = GlobalKey();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  void _lire(String texte) => setState(() => _lien = nettoyerLien(texte));

  Future<void> _coller() async {
    final texte = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (texte == null || !mounted) return;
    _champ.text = texte;
    _lire(texte);
  }

  @override
  Widget build(BuildContext context) => Ecran(
    titre: 'Le Labo',
    enfants: [
      const TitrePage(
        'Nettoyer un lien',
        note:
            'Collez un lien : le Labo montre où il mène et retire ce qui sert '
            'à vous suivre. Tout se passe sur cet appareil.',
      ),
      TextField(
        key: _saisie,
        controller: _champ,
        minLines: 1,
        maxLines: 4,
        keyboardType: TextInputType.url,
        autocorrect: false,
        style: context.typo.resume,
        decoration: InputDecoration(
          hintText: 'https://…',
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            tooltip: 'Coller',
            icon: const Icon(Icons.content_paste_rounded),
            onPressed: _coller,
          ),
        ),
        onChanged: _lire,
      ),
      const SizedBox(height: 20),
      if (_lien case final lien?)
        ResultatLien(key: ValueKey(lien.original), lien: lien)
      else if (_champ.text.isNotEmpty)
        Text('Je ne vois pas de lien là-dedans.', style: context.typo.resume),
    ],
  );
}

/// Où mène un lien, ce qui en a été retiré, et ce qu'on en fait.
class ResultatLien extends StatefulWidget {
  const ResultatLien({super.key, required this.lien});

  final LienNettoye lien;

  @override
  State<ResultatLien> createState() => _ResultatLienState();
}

class _ResultatLienState extends State<ResultatLien> {
  late LienNettoye _lien = widget.lien;
  bool _deplie = false;
  String? _erreur;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    final propre = _lien.propre.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Encart(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CE LIEN MÈNE À', style: typo.signe),
              const SizedBox(height: 4),
              Text(_lien.site, style: typo.titreUne),
              const SizedBox(height: 6),
              SelectableText(propre, style: typo.note),
              if (_lien.propre.scheme == 'http') ...[
                const SizedBox(height: 6),
                Text(
                  'Connexion non chiffrée : n’y tapez ni mot de passe, ni '
                  'numéro de carte.',
                  style: typo.note.copyWith(color: context.encres.rouge),
                ),
              ],
            ],
          ),
        ),
        if (_lien.raccourci) ..._raccourci(context),
        for (final n in _lien.notes)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(n, style: typo.resume),
          ),
        if (_lien.retires.isNotEmpty) ...[
          const Etiquette(label: 'Retiré du lien'),
          for (final t in _lien.retires)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${t.nom}, ${t.qui}. ',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: t.explication),
                  ],
                ),
                style: typo.resume,
              ),
            ),
        ] else if (!_lien.raccourci)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'Aucun mouchard connu dans ce lien.',
              style: typo.resume,
            ),
          ),
        if (_lien.gardes.isNotEmpty || _lien.inconnus.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                for (final (nom, role) in _lien.gardes)
                  '« $nom » reste : $role.',
                if (_lien.inconnus.isNotEmpty)
                  'Laissé en place, faute de savoir à quoi ça sert : '
                      '${_lien.inconnus.join(', ')}.',
              ].join('\n'),
              style: typo.note,
            ),
          ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: propre));
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Lien propre copié.')));
          },
          icon: const Icon(Icons.copy_rounded),
          label: Text(_lien.change ? 'Copier le lien propre' : 'Copier'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () =>
                    SharePlus.instance.share(ShareParams(uri: _lien.propre)),
                child: const Text('Partager'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () => ouvrirLien(context, propre, deLui: true),
                child: const Text('Ouvrir'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Le Labo dit où mène un lien, jamais s’il est sûr. Lisez bien le nom '
          'du site avant d’ouvrir.',
          style: typo.note,
        ),
      ],
    );
  }

  List<Widget> _raccourci(BuildContext context) => [
    const SizedBox(height: 12),
    Text(
      'C’est un lien raccourci : la vraie destination est cachée derrière. '
      'Pour la connaître, le Labo doit demander à ${_lien.site}, qui verra '
      'passer la demande.',
      style: context.typo.resume,
    ),
    const SizedBox(height: 10),
    OutlinedButton(
      onPressed: _deplie ? null : _deplier,
      child: Text(_deplie ? 'Je demande…' : 'Montrer la vraie adresse'),
    ),
    if (_erreur != null)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(_erreur!, style: context.typo.note),
      ),
  ];

  /// Suit les renvois sans ouvrir la page d'arrivée.
  Future<void> _deplier() async {
    setState(() {
      _deplie = true;
      _erreur = null;
    });
    final client = http.Client();
    var uri = _lien.propre;
    try {
      for (var i = 0; i < 6; i++) {
        final r = await client
            .send(http.Request('HEAD', uri)..followRedirects = false)
            .timeout(const Duration(seconds: 10));
        await r.stream.drain<void>();
        final suite = r.headers['location'];
        if (r.statusCode < 300 || r.statusCode >= 400 || suite == null) break;
        uri = uri.resolve(suite);
        // Arrivé chez quelqu'un d'autre qu'un raccourcisseur : on s'arrête là,
        // le site de destination n'a pas à savoir qu'on regarde.
        if (!(nettoyerLien(uri.toString())?.raccourci ?? false)) break;
      }
      final lien = nettoyerLien(uri.toString());
      if (!mounted) return;
      setState(() {
        _deplie = false;
        if (lien == null || lien.raccourci) {
          _erreur = 'Ce service n’a pas voulu dire où mène le lien.';
        } else {
          _lien = lien;
        }
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _deplie = false;
        _erreur = 'Pas de réponse. Vérifiez votre connexion.';
      });
    } finally {
      client.close();
    }
  }
}

/// Lit un QR code et montre l'adresse avant d'ouvrir quoi que ce soit.
class QrScreen extends StatefulWidget {
  const QrScreen({super.key});

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final _camera = MobileScannerController(formats: [BarcodeFormat.qrCode]);

  /// Déplier ne doit pas éteindre la caméra.
  final _viseur = GlobalKey();
  String? _texte;
  String? _message;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _lu(BarcodeCapture capture) {
    final texte = capture.barcodes.firstOrNull?.rawValue;
    if (texte == null || _texte != null) return;
    HapticFeedback.mediumImpact();
    _camera.stop();
    setState(() => _texte = texte);
  }

  Future<void> _depuisPhoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (photo == null) return;
    BarcodeCapture? capture;
    try {
      capture = await _camera.analyzeImage(photo.path);
    } on Object catch (e) {
      debugPrint('QR code illisible : $e');
    }
    if (!mounted) return;
    if (capture?.barcodes.isEmpty ?? true) {
      setState(() => _message = 'Pas de QR code dans cette image.');
    } else {
      _lu(capture!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texte = _texte;
    final lien = texte == null ? null : nettoyerLien(texte);
    return Ecran(
      titre: 'Le Labo',
      enfants: [
        const TitrePage(
          'Lire un QR code',
          note:
              'Un QR code cache son adresse. Le Labo la montre, et n’ouvre rien '
              'sans vous.',
        ),
        if (texte == null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 1,
              child: MobileScanner(
                key: _viseur,
                controller: _camera,
                onDetect: _lu,
                placeholderBuilder: (context) =>
                    ColoredBox(color: context.encres.papierCreux),
                errorBuilder: (context, erreur) => ColoredBox(
                  color: context.encres.papierCreux,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        erreur.errorCode ==
                                MobileScannerErrorCode.permissionDenied
                            ? 'L’appareil photo est fermé pour cette app. Vous '
                                  'pouvez l’autoriser dans les réglages de '
                                  'l’appareil, ou choisir une image.'
                            : 'L’appareil photo n’est pas disponible. '
                                  'Choisissez une image.',
                        textAlign: TextAlign.center,
                        style: context.typo.resume,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _depuisPhoto,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choisir une image'),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_message!, style: context.typo.note),
            ),
        ] else ...[
          if (lien != null)
            ResultatLien(lien: lien)
          else
            Encart(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('CE QR CODE CONTIENT', style: context.typo.signe),
                  const SizedBox(height: 6),
                  SelectableText(texte, style: context.typo.resume),
                ],
              ),
            ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () {
              setState(() {
                _texte = null;
                _message = null;
              });
              _camera.start();
            },
            child: const Text('Lire un autre code'),
          ),
        ],
      ],
    );
  }
}

/// Retire d'une photo le lieu, la date et l'appareil.
class PhotoScreen extends StatefulWidget {
  const PhotoScreen({super.key, this.chemin});

  final String? chemin;

  @override
  State<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends State<PhotoScreen> {
  PhotoNettoyee? _photo;
  bool _travaille = false;
  bool _echec = false;

  @override
  void initState() {
    super.initState();
    if (widget.chemin case final chemin?) _nettoyer(File(chemin));
  }

  Future<void> _choisir() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (photo != null) await _nettoyer(File(photo.path));
  }

  Future<void> _nettoyer(File fichier) async {
    setState(() {
      _travaille = true;
      _echec = false;
    });
    PhotoNettoyee? photo;
    try {
      final octets = await fichier.readAsBytes();
      try {
        photo = await compute(retirerLieu, octets);
      } on FormatInconnu {
        photo = await _convertir(octets);
      }
    } on Object catch (e) {
      debugPrint('Photo illisible : $e');
    }
    if (!mounted) return;
    setState(() {
      _travaille = false;
      _photo = photo;
      _echec = photo == null;
    });
  }

  /// HEIC et autres : le téléphone sait les lire, on en refait un JPEG neuf,
  /// sans aucune note.
  static Future<PhotoNettoyee> _convertir(Uint8List octets) async {
    final codec = await ui.instantiateImageCodec(octets);
    final image = (await codec.getNextFrame()).image;
    final pixels = await image.toByteData();
    final (l, h) = (image.width, image.height);
    image.dispose();
    codec.dispose();
    final jpeg = await compute(
      (Uint8List rgba) => img.encodeJpg(
        img.Image.fromBytes(
          width: l,
          height: h,
          bytes: rgba.buffer,
          numChannels: 4,
        ),
        quality: 92,
      ),
      pixels!.buffer.asUint8List(),
    );
    return PhotoNettoyee(octets: jpeg, extension: 'jpg', refaite: true);
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    final typo = context.typo;
    return Ecran(
      titre: 'Le Labo',
      enfants: [
        const TitrePage(
          'Retirer le lieu d’une photo',
          note:
              'Une photo transporte des notes invisibles, les données EXIF : '
              'l’endroit exact où elle a été prise, la date et l’heure, le '
              'modèle de l’appareil et ses réglages. Publiée telle quelle, '
              'elle peut donner votre adresse. Le Labo efface toutes ces notes '
              'de la copie à partager, et ne garde que le sens de l’image. '
              'L’original ne bouge pas, et rien ne quitte cet appareil.',
        ),
        if (_travaille)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (photo != null) ...[
          Image.memory(
            photo.octets,
            height: 260,
            cacheWidth: 1200,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 16),
          Encart(child: Text(_constat(photo), style: typo.resume)),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => SharePlus.instance.share(
              ShareParams(
                files: [
                  XFile.fromData(
                    photo.octets,
                    mimeType: photo.extension == 'png'
                        ? 'image/png'
                        : 'image/jpeg',
                  ),
                ],
                fileNameOverrides: ['photo.${photo.extension}'],
              ),
            ),
            icon: const Icon(Icons.ios_share),
            label: const Text('Partager la photo propre'),
          ),
        ],
        if (_echec)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Je n’arrive pas à lire cette image. Essayez avec une autre.',
              style: typo.resume,
            ),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _travaille ? null : _choisir,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(photo == null ? 'Choisir une photo' : 'Une autre photo'),
        ),
      ],
    );
  }

  static String _constat(PhotoNettoyee p) {
    if (p.refaite) {
      return 'Le Labo a refait cette photo à neuf, en JPEG : le lieu, la date '
          'et l’appareil n’ont pas suivi.';
    }
    if (p.rienTrouve) {
      return 'Cette photo ne disait ni où, ni quand, ni avec quoi elle a été '
          'prise. La copie propre est prête quand même.';
    }
    final notes = [
      if (p.lieu case (final lat, final lon))
        'l’endroit exact (${lat.toStringAsFixed(4).replaceAll('.', ',')} ; '
            '${lon.toStringAsFixed(4).replaceAll('.', ',')})',
      if (p.prise != null) 'la date et l’heure',
      if (p.appareil case final a?) 'l’appareil ($a)',
    ];
    return 'Cette photo contenait ${notes.join(', ')}. '
        '${p.lieu == null ? 'Pas de lieu dedans, c’est déjà ça. ' : ''}'
        'La copie propre n’en dit plus rien.';
  }
}
