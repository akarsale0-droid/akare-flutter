const _publicBucketMarker = '/storage/v1/object/public/property-images/';
const _fullVariantMarker = '/v2/full/';
const _thumbnailVariantMarker = '/v2/thumbs/';

/// Returns a thumbnail URL only for images uploaded by the optimized v2 flow.
/// Older Supabase URLs and external images remain untouched.
String? thumbnailUrlFor(String imageUrl) {
  final uri = Uri.tryParse(imageUrl);
  if (uri == null) return null;
  if (uri.host == 'res.cloudinary.com' && uri.path.contains('/image/upload/')) {
    return uri
        .replace(
          path: uri.path.replaceFirst(
            '/image/upload/',
            '/image/upload/c_fill,w_360,h_270,q_auto,f_auto/',
          ),
        )
        .toString();
  }
  if (!uri.path.contains(_publicBucketMarker)) return null;
  if (!uri.path.contains(_fullVariantMarker)) return null;
  return uri
      .replace(
        path: uri.path.replaceFirst(
          _fullVariantMarker,
          _thumbnailVariantMarker,
        ),
      )
      .toString();
}

/// Returns the storage object path(s) represented by a public image URL.
/// Versioned uploads include both the full-size optimized image and its thumb.
List<String> storageObjectPathsForUrl(String imageUrl) {
  final uri = Uri.tryParse(imageUrl);
  if (uri == null) return const [];
  final markerIndex = uri.path.indexOf(_publicBucketMarker);
  if (markerIndex < 0) return const [];

  final path = Uri.decodeComponent(
    uri.path.substring(markerIndex + _publicBucketMarker.length),
  );
  if (path.isEmpty) return const [];

  final paths = <String>[path];
  if (path.contains(_fullVariantMarker)) {
    paths.add(path.replaceFirst(_fullVariantMarker, _thumbnailVariantMarker));
  }
  return paths;
}
