import 'package:flutter_test/flutter_test.dart';

import 'package:aqarat_flutter/image_urls.dart';

void main() {
  const fullUrl =
      'https://demo.supabase.co/storage/v1/object/public/property-images/properties/v2/full/photo-1.jpg';
  const legacyUrl =
      'https://demo.supabase.co/storage/v1/object/public/property-images/properties/old-photo.jpg';

  test('new optimized uploads resolve to the corresponding thumbnail', () {
    expect(
      thumbnailUrlFor(fullUrl),
      'https://demo.supabase.co/storage/v1/object/public/property-images/properties/v2/thumbs/photo-1.jpg',
    );
  });

  test('Cloudinary images use an on-demand resized thumbnail', () {
    expect(
      thumbnailUrlFor(
        'https://res.cloudinary.com/demo/image/upload/v1/aqarak/properties/photo.jpg',
      ),
      'https://res.cloudinary.com/demo/image/upload/c_fill,w_360,h_270,q_auto,f_auto/v1/aqarak/properties/photo.jpg',
    );
  });

  test('legacy and external URLs do not invent a thumbnail path', () {
    expect(thumbnailUrlFor(legacyUrl), isNull);
    expect(thumbnailUrlFor('https://images.example.com/photo.jpg'), isNull);
  });

  test(
    'new upload cleanup includes both the optimized full image and thumb',
    () {
      expect(storageObjectPathsForUrl(fullUrl), [
        'properties/v2/full/photo-1.jpg',
        'properties/v2/thumbs/photo-1.jpg',
      ]);
    },
  );

  test('legacy cleanup retains only the existing storage object', () {
    expect(storageObjectPathsForUrl(legacyUrl), ['properties/old-photo.jpg']);
    expect(
      storageObjectPathsForUrl('https://images.example.com/photo.jpg'),
      isEmpty,
    );
  });
}
