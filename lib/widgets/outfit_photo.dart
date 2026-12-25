import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/firestore_photo_service.dart';

/// Renders both remotely hosted URLs and photos stored in Mehru's Firestore.
class OutfitPhoto extends StatefulWidget {
  const OutfitPhoto(
    this.url, {
    super.key,
    this.fit,
    this.loading = const SizedBox.shrink(),
    required this.fallback,
  });

  final String url;
  final BoxFit? fit;
  final Widget loading;
  final Widget fallback;

  @override
  State<OutfitPhoto> createState() => _OutfitPhotoState();
}

class _OutfitPhotoState extends State<OutfitPhoto> {
  Future<Uint8List>? _photo;

  void _load() {
    final path = FirestorePhotoService.outfitPath(widget.url);
    _photo = path == null ? null : FirestorePhotoService.readOutfit(path);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OutfitPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_photo == null) {
      return Image.network(
        widget.url,
        fit: widget.fit,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : widget.loading,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }
    return FutureBuilder<Uint8List>(
      key: ValueKey(widget.url),
      future: _photo,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.loading;
        }
        final bytes = snapshot.data;
        if (bytes == null) return widget.fallback;
        return Image.memory(
          bytes,
          fit: widget.fit,
          errorBuilder: (_, _, _) => widget.fallback,
        );
      },
    );
  }
}
