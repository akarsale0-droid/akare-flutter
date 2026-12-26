import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'image_urls.dart';

class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    this.preferThumbnail = false,
    this.fit = BoxFit.cover,
    this.cacheWidth = 1200,
    this.placeholderColor = const Color(0xffe3f2ee),
  });

  final String url;
  final bool preferThumbnail;
  final BoxFit fit;
  final int cacheWidth;
  final Color placeholderColor;

  @override
  Widget build(BuildContext context) {
    final imageUrl = url.trim();
    if (imageUrl.isEmpty) return _placeholder(failed: true);

    final thumbnailUrl = preferThumbnail ? thumbnailUrlFor(imageUrl) : null;
    if (thumbnailUrl == null) {
      return _cached(imageUrl, decodeWidth: cacheWidth);
    }
    return _cached(thumbnailUrl, decodeWidth: 360, fallbackUrl: imageUrl);
  }

  Widget _cached(
    String imageUrl, {
    required int decodeWidth,
    String? fallbackUrl,
  }) => CachedNetworkImage(
    imageUrl: imageUrl,
    fit: fit,
    memCacheWidth: decodeWidth,
    fadeInDuration: const Duration(milliseconds: 120),
    placeholderFadeInDuration: const Duration(milliseconds: 80),
    placeholder: (_, _) => _placeholder(),
    errorWidget: (_, _, _) => fallbackUrl == null
        ? _placeholder(failed: true)
        : _cached(fallbackUrl, decodeWidth: cacheWidth),
  );

  Widget _placeholder({bool failed = false}) => ColoredBox(
    color: placeholderColor,
    child: Center(
      child: Icon(
        failed ? Icons.image_not_supported_outlined : Icons.image_outlined,
        color: const Color(0xff71847f),
        size: 23,
      ),
    ),
  );
}
