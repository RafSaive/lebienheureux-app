import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'image_fondue.dart';

/// Ne réveille pas le réseau, même si le fichier en cache est périmé.
/// Un aperçu et une page voisine ne révèlent rien au site.
class PhotoLocale extends StatefulWidget {
  const PhotoLocale({
    super.key,
    required this.url,
    this.secours,
    this.legende,
    this.format,
    this.fit = BoxFit.cover,
    this.absente,
  });
  final String url;
  final String? secours, legende;
  final double? format;
  final BoxFit fit;
  final WidgetBuilder? absente;

  @override
  State<PhotoLocale> createState() => _PhotoLocaleState();
}

class _PhotoLocaleState extends State<PhotoLocale> {
  late Future<ImageProvider?> _photo = _lire();
  Future<ImageProvider?> _lire() async {
    final cache = CachedNetworkImageProvider.defaultCacheManager;
    for (final url in {widget.url, ?widget.secours}) {
      try {
        final copie = await cache.getFileFromCache(url);
        if (copie != null && await copie.file.exists()) {
          return FileImage(copie.file);
        }
      } on Object {
        // Un fichier effacé entre-temps ne doit jamais bloquer la lecture.
      }
    }
    return null;
  }

  @override
  void didUpdateWidget(PhotoLocale ancienne) {
    super.didUpdateWidget(ancienne);
    if (widget.url != ancienne.url || widget.secours != ancienne.secours) {
      _photo = _lire();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ImageProvider?>(
    future: _photo,
    builder: (context, etat) {
      final image = etat.data;
      if (image == null || etat.connectionState != ConnectionState.done) {
        return widget.absente?.call(context) ?? const SizedBox.shrink();
      }
      final photo = ImageFondue(
        image: image,
        fit: widget.fit,
        semanticLabel: widget.legende,
        excludeFromSemantics: widget.legende == null,
        siPanne: widget.absente,
      );
      return widget.format == null
          ? photo
          : AspectRatio(aspectRatio: widget.format!, child: photo);
    },
  );
}
