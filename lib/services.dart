import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import 'models.dart';
import 'image_urls.dart';
import 'cloudinary_upload.dart';

SupabaseClient get supabase => Supabase.instance.client;

Future<String> submitPropertyRequest({
  required String title,
  required num price,
  String? priceLabel,
  String? city,
  num? area,
  int? rooms,
  required String type,
  required String propertyType,
  String? description,
  String? contactPhone,
  List<String> images = const [],
}) async {
  final result = await supabase.rpc(
    'submit_property_request',
    params: {
      'p_title': title.trim(),
      'p_price': price,
      'p_price_label': priceLabel?.trim().isEmpty == true ? null : priceLabel?.trim(),
      'p_city': city?.trim().isEmpty == true ? null : city?.trim(),
      'p_area': area,
      'p_rooms': rooms,
      'p_type': type,
      'p_property_type': propertyType,
      'p_description': description?.trim().isEmpty == true ? null : description?.trim(),
      'p_contact_phone': contactPhone?.trim().isEmpty == true ? null : contactPhone?.trim(),
      'p_images': images,
    },
  );
  if (result is! String || result.isEmpty) {
    throw Exception('تعذر إرسال طلب العقار.');
  }
  return result;
}

Future<List<Property>> fetchProperties({
  String? query,
  DealType? type,
  num? minPrice,
  num? maxPrice,
  int? minRooms,
  num? minArea,
  String propertyType = 'all',
  String sort = 'newest',
  bool includeUnpublished = false,
  int page = 0,
  int pageSize = 20,
}) async {
  Future<List<dynamic>> runQuery({required bool filterPublished}) async {
    var request = supabase.from('properties').select();
    if (type != null) {
      request = request.eq('type', type == DealType.rent ? 'rent' : 'sale');
    }
    if (minPrice != null) request = request.gte('price', minPrice);
    if (maxPrice != null) request = request.lte('price', maxPrice);
    if (minRooms != null) request = request.gte('rooms', minRooms);
    if (minArea != null) request = request.gte('area', minArea);
    if (propertyType == 'villa_farm') {
      request = request.inFilter('property_type', ['villa', 'farm']);
    } else if (propertyType != 'all') {
      request = request.eq('property_type', propertyType);
    }
    if (filterPublished) request = request.eq('is_published', true);
    final orderColumn = sort == 'cheapest' ? 'price' : 'created_at';
    final rows = await request
        .order('sold', ascending: true)
        .order('is_featured', ascending: false)
        .order(orderColumn, ascending: sort == 'cheapest' ? true : false)
        .range(page * pageSize, (page + 1) * pageSize - 1);
    return List<dynamic>.from(rows as List);
  }

  List<dynamic> rows;
  try {
    rows = await runQuery(filterPublished: !includeUnpublished);
  } on PostgrestException catch (error) {
    // Keep visitor browsing working while an older database is waiting for
    // the is_published migration. The migration remains required to hide
    // unpublished listings from visitors.
    final missingPublishedColumn =
        error.code == '42703' ||
        error.code == 'PGRST204' ||
        error.message.toLowerCase().contains('is_published');
    if (!missingPublishedColumn || includeUnpublished) rethrow;
    rows = await runQuery(filterPublished: false);
  }
  final normalized = query?.trim().toLowerCase();
  return rows
      .map((row) => Property.fromMap(Map<String, dynamic>.from(row as Map)))
      .where(
        (property) =>
            normalized == null ||
            normalized.isEmpty ||
            property.title.toLowerCase().contains(normalized) ||
            (property.city ?? '').toLowerCase().contains(normalized),
      )
      .toList();
}

Future<Property?> fetchProperty(String id) async {
  final row = await supabase
      .from('properties')
      .select()
      .eq('id', id)
      .maybeSingle();
  return row == null ? null : Property.fromMap(Map<String, dynamic>.from(row));
}

Future<List<Property>> fetchFavoriteProperties() async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return const [];
  final reactions = await supabase
      .from('property_reactions')
      .select('property_id')
      .eq('user_id', userId)
      .eq('reaction_type', 'favorite');
  final ids = (reactions as List)
      .map((row) => (row as Map)['property_id'] as String)
      .toList();
  if (ids.isEmpty) return const [];
  final rows = await supabase
      .from('properties')
      .select()
      .inFilter('id', ids)
      .order('created_at', ascending: false);
  return (rows as List)
      .map((row) => Property.fromMap(Map<String, dynamic>.from(row)))
      .toList();
}

Future<Profile?> fetchProfile(String userId) async {
  final row = await supabase
      .from('profiles')
      .select('id, full_name, role')
      .eq('id', userId)
      .maybeSingle();
  return row == null ? null : Profile.fromMap(Map<String, dynamic>.from(row));
}

Future<({List<PropertyReaction> reactions, List<PropertyComment> comments})>
fetchInteractions(String propertyId) async {
  final results = await Future.wait([
    supabase.from('property_reactions').select().eq('property_id', propertyId),
    supabase
        .from('property_comments')
        .select()
        .eq('property_id', propertyId)
        .order('created_at', ascending: false),
  ]);
  return (
    reactions: (results[0] as List)
        .map(
          (row) =>
              PropertyReaction.fromMap(Map<String, dynamic>.from(row as Map)),
        )
        .toList(),
    comments: (results[1] as List)
        .map(
          (row) =>
              PropertyComment.fromMap(Map<String, dynamic>.from(row as Map)),
        )
        .toList(),
  );
}

Future<void> toggleReaction({
  required String propertyId,
  required ReactionType type,
  String? emoji,
}) async {
  var userId = supabase.auth.currentUser?.id;
  if (userId == null) {
    try {
      final response = await supabase.auth.signInAnonymously();
      userId = response.user?.id;
    } on AuthException {
      throw Exception('يرجى تسجيل الدخول للتفاعل.');
    }
  }
  if (userId == null) throw Exception('يرجى تسجيل الدخول للتفاعل.');
  final typeName = switch (type) {
    ReactionType.like => 'like',
    ReactionType.favorite => 'favorite',
    ReactionType.emoji => 'emoji',
  };
  final existing = await supabase
      .from('property_reactions')
      .select('id, emoji')
      .eq('property_id', propertyId)
      .eq('user_id', userId)
      .eq('reaction_type', typeName)
      .maybeSingle();
  if (existing != null &&
      type == ReactionType.emoji &&
      emoji != null &&
      existing['emoji'] != emoji) {
    await supabase
        .from('property_reactions')
        .update({'emoji': emoji})
        .eq('id', existing['id']);
  } else if (existing != null) {
    await supabase.from('property_reactions').delete().eq('id', existing['id']);
  } else {
    await supabase.from('property_reactions').insert({
      'property_id': propertyId,
      'user_id': userId,
      'reaction_type': typeName,
      'emoji': type == ReactionType.emoji ? (emoji ?? '👍') : null,
    });
  }
}

Future<void> addComment(String propertyId, String body) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) throw Exception('سجّل الدخول أولاً لإضافة تعليق.');
  final trimmed = body.trim();
  if (trimmed.isEmpty) return;
  await supabase.from('property_comments').insert({
    'property_id': propertyId,
    'user_id': userId,
    'body': trimmed,
  });
}

Future<void> reportComment(String commentId, String reason) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) throw Exception('سجّل الدخول للإبلاغ عن تعليق.');
  final trimmed = reason.trim();
  if (trimmed.length < 3) return;
  await supabase.from('comment_reports').insert({
    'comment_id': commentId,
    'reporter_id': userId,
    'reason': trimmed,
  });
}

Future<List<PropertyComment>> fetchAdminComments() async {
  final rows = await supabase
      .from('property_comments')
      .select()
      .order('created_at', ascending: false);
  return (rows as List)
      .map((row) => PropertyComment.fromMap(Map<String, dynamic>.from(row)))
      .toList();
}

Future<List<AdminPropertyLike>> fetchAdminPropertyLikes() async {
  final rows = await supabase.rpc('admin_list_property_likes');
  return (rows as List)
      .map(
        (row) =>
            AdminPropertyLike.fromMap(Map<String, dynamic>.from(row as Map)),
      )
      .toList();
}

Future<List<CommentReport>> fetchCommentReports() async {
  final rows = await supabase
      .from('comment_reports')
      .select()
      .order('created_at', ascending: false);
  return (rows as List)
      .map((row) => CommentReport.fromMap(Map<String, dynamic>.from(row)))
      .toList();
}

Future<void> updateCommentStatus(String id, String status) async {
  await supabase
      .from('property_comments')
      .update({'status': status})
      .eq('id', id);
}

Future<void> deleteCommentAsAdmin(String id) async {
  await supabase.from('property_comments').delete().eq('id', id);
}

Future<void> updateReportStatus(String id, String status) async {
  await supabase
      .from('comment_reports')
      .update({'status': status})
      .eq('id', id);
}

Future<void> recordPropertyView(String propertyId) async {
  final userId = supabase.auth.currentUser?.id;
  await supabase.rpc(
    'record_property_view',
    params: {
      'p_property_id': propertyId,
      'p_session_id':
          userId ?? 'guest-${DateTime.now().millisecondsSinceEpoch}',
    },
  );
}

Future<String> saveProperty({
  String? id,
  required String title,
  required num price,
  String? priceLabel,
  String currency = 'syp',
  String? city,
  num? area,
  int? rooms,
  required DealType type,
  String? description,
  String? contactPhone,
  required List<String> images,
  required bool sold,
  String propertyType = 'apartment',
  double? latitude,
  double? longitude,
  bool isFeatured = false,
  num? oldPrice,
  bool isPublished = true,
  DateTime? publishedAt,
}) async {
  final payload = <String, dynamic>{
    'title': title.trim(),
    'price': price,
    'price_label': priceLabel?.trim().isEmpty == true ? null : priceLabel?.trim(),
    'price_currency': 'syp',
    'city': city?.trim().isEmpty == true ? null : city?.trim(),
    'area': area,
    'rooms': rooms,
    'type': type == DealType.rent ? 'rent' : 'sale',
    'description': description?.trim().isEmpty == true
        ? null
        : description?.trim(),
    'contact_phone': contactPhone?.trim().isEmpty == true
        ? null
        : contactPhone?.trim(),
    'images': images,
    'sold': sold,
    'property_type': propertyType,
    'latitude': latitude,
    'longitude': longitude,
    'is_featured': isFeatured,
    'old_price': oldPrice,
    'is_published': isPublished,
    'created_at': publishedAt?.toUtc().toIso8601String(),
  };

  if (id != null) {
    await supabase.from('properties').update(payload).eq('id', id);
    return id;
  }

  final row = await supabase
      .from('properties')
      .insert(payload)
      .select('id')
      .single();
  return row['id'] as String;
}

Future<void> deleteProperty(String id) async {
  final row = await supabase
      .from('properties')
      .select('images')
      .eq('id', id)
      .maybeSingle();
  final images = List<String>.from(row?['images'] as List? ?? const []);
  await supabase.from('properties').delete().eq('id', id);
  // The database deletion is the authoritative operation. If an old or
  // malformed image URL cannot be removed from Storage, keep the property
  // deletion successful and avoid showing a false failure to the admin.
  try {
    await deletePropertyImages(images);
  } catch (_) {}
}

Exception _demoMigrationRequired(Object error) {
  if (error is PostgrestException &&
      (error.code == '42703' ||
          error.code == 'PGRST204' ||
          error.message.contains('is_demo'))) {
    return Exception(
      'ميزة البيانات التجريبية غير مفعلة في قاعدة البيانات. طبّق ملف '
      'supabase/migrations/20261207_demo_properties.sql في Supabase SQL Editor ثم أعد المحاولة.',
    );
  }
  return Exception(error.toString());
}

Future<int> createDemoProperties() async {
  List<dynamic> existing;
  try {
    existing = await supabase
        .from('properties')
        .select('id')
        .eq('is_demo', true)
        .limit(1);
  } catch (error) {
    throw _demoMigrationRequired(error);
  }
  if (existing.isNotEmpty) {
    throw Exception(
      'البيانات التجريبية موجودة مسبقًا. احذفها أولًا ثم أعد الإنشاء.',
    );
  }
  final demoRows = [
    {
      'title': 'شقة عصرية بإطلالة جميلة',
      'price': 78000,
      'price_currency': 'syp',
      'city': 'دمشق - المزة',
      'area': 145,
      'rooms': 3,
      'type': 'sale',
      'property_type': 'apartment',
      'description':
          'شقة جاهزة للسكن، تشطيب ممتاز، قريبة من الخدمات والمواصلات.',
      'contact_phone': '00963999999999',
      'images': [
        'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?w=1200',
      ],
      'is_featured': true,
      'is_published': true,
      'is_demo': true,
    },
    {
      'title': 'فيلا عائلية مع حديقة',
      'price': 220000,
      'price_currency': 'syp',
      'city': 'ريف دمشق - الصبورة',
      'area': 420,
      'rooms': 5,
      'type': 'sale',
      'property_type': 'villa',
      'description':
          'فيلا واسعة مع حديقة وموقف سيارات، مناسبة للعائلات والاستثمار.',
      'contact_phone': '00963998888888',
      'images': [
        'https://images.unsplash.com/photo-1613490493576-7fde63acd811?w=1200',
      ],
      'old_price': 245000,
      'is_featured': true,
      'is_published': true,
      'is_demo': true,
    },
    {
      'title': 'أرض استثمارية على الطريق الرئيسي',
      'price': 950000000,
      'price_currency': 'syp',
      'city': 'ريف دمشق - الكسوة',
      'area': 1200,
      'type': 'sale',
      'property_type': 'land',
      'description':
          'أرض مناسبة لمشروع تجاري أو سكني، موقع واضح وقابل للاستثمار.',
      'contact_phone': '00963997777777',
      'images': [
        'https://images.unsplash.com/photo-1500382017468-9049fed6d8b6?w=1200',
      ],
      'is_featured': false,
      'is_published': true,
      'is_demo': true,
    },
    {
      'title': 'محل تجاري جاهز للعمل',
      'price': 45000,
      'price_currency': 'syp',
      'city': 'دمشق - البرامكة',
      'area': 85,
      'type': 'rent',
      'property_type': 'shop',
      'description':
          'محل على شارع حيوي، واجهة زجاجية وتجهيز مناسب لمختلف الأنشطة.',
      'contact_phone': '00963996666666',
      'images': [
        'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?w=1200',
      ],
      'is_featured': false,
      'is_published': true,
      'is_demo': true,
    },
  ];
  try {
    await supabase.from('properties').insert(demoRows);
  } catch (error) {
    throw _demoMigrationRequired(error);
  }
  return demoRows.length;
}

Future<int> deleteDemoProperties() async {
  List<dynamic> rows;
  try {
    rows = await supabase.from('properties').select('id').eq('is_demo', true);
  } catch (error) {
    throw _demoMigrationRequired(error);
  }
  final ids = rows.map((row) => (row as Map)['id'] as String).toList();
  if (ids.isNotEmpty) {
    try {
      await supabase.from('properties').delete().inFilter('id', ids);
    } catch (error) {
      throw _demoMigrationRequired(error);
    }
  }
  return ids.length;
}

Future<void> updateSold(String id, bool sold) async {
  await supabase.from('properties').update({'sold': sold}).eq('id', id);
}

Future<void> updatePublished(String id, bool isPublished) async {
  await supabase
      .from('properties')
      .update({'is_published': isPublished})
      .eq('id', id);
}

Future<List<String>> uploadPropertyImages(List<XFile> files) async {
  final urls = <String>[];
  for (final file in files) {
    urls.add(await _uploadOptimizedImage(file, 'properties'));
  }
  return urls;
}

Future<Map<String, Uint8List>> _encodeImageVariants(Uint8List bytes) =>
    compute(_createImageVariants, bytes);

Map<String, Uint8List> _createImageVariants(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('تعذر قراءة ملف الصورة.');
  final oriented = img.bakeOrientation(decoded);
  final full = _resizeWithinBounds(oriented, maxWidth: 1280, maxHeight: 960);
  final thumbnail = _resizeWithinBounds(
    oriented,
    maxWidth: 360,
    maxHeight: 270,
  );
  return {
    'full': Uint8List.fromList(img.encodeJpg(full, quality: 72)),
    'thumbnail': Uint8List.fromList(img.encodeJpg(thumbnail, quality: 56)),
  };
}

img.Image _resizeWithinBounds(
  img.Image source, {
  required int maxWidth,
  required int maxHeight,
}) {
  final scale = math.min(
    1.0,
    math.min(maxWidth / source.width, maxHeight / source.height),
  );
  final width = (source.width * scale).round();
  final height = (source.height * scale).round();
  if (width == source.width && height == source.height) return source;
  return img.copyResize(source, width: width, height: height);
}

Future<String> _uploadOptimizedImage(XFile file, String category) async {
  final variants = await _encodeImageVariants(await file.readAsBytes());
  if (cloudinaryIsConfigured) {
    return uploadToCloudinary(
      bytes: variants['full']!,
      filename: '${DateTime.now().microsecondsSinceEpoch}.jpg',
      category: category,
    );
  }
  final name = file.name
      .replaceFirst(RegExp(r'\.[^.]+$'), '')
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  final safeName = name.isEmpty ? 'image' : name;
  final baseName = '${DateTime.now().microsecondsSinceEpoch}-$safeName.jpg';
  final fullPath = '$category/v2/full/$baseName';
  final thumbnailPath = '$category/v2/thumbs/$baseName';
  final bucket = supabase.storage.from('property-images');

  try {
    await bucket.uploadBinary(
      fullPath,
      variants['full']!,
      fileOptions: const FileOptions(
        upsert: false,
        contentType: 'image/jpeg',
        cacheControl: '31536000',
      ),
    );
    await bucket.uploadBinary(
      thumbnailPath,
      variants['thumbnail']!,
      fileOptions: const FileOptions(
        upsert: false,
        contentType: 'image/jpeg',
        cacheControl: '31536000',
      ),
    );
  } catch (_) {
    try {
      await bucket.remove([fullPath, thumbnailPath]);
    } catch (_) {}
    rethrow;
  }
  return bucket.getPublicUrl(fullPath);
}

Future<void> deletePropertyImages(List<String> urls) async {
  final paths = urls.expand(storageObjectPathsForUrl).toSet().toList();
  if (paths.isNotEmpty) {
    await supabase.storage.from('property-images').remove(paths);
  }
}

Future<List<PaidAd>> fetchActivePaidAds() async {
  final rows = await supabase
      .from('paid_ads')
      .select()
      .eq('is_active', true)
      .order('sort_order', ascending: true)
      .order('created_at', ascending: false);
  return (rows as List)
      .map((row) => PaidAd.fromMap(Map<String, dynamic>.from(row)))
      .toList();
}

Future<List<PaidAd>> fetchAdminPaidAds() async {
  final rows = await supabase
      .from('paid_ads')
      .select()
      .order('is_active', ascending: false)
      .order('sort_order', ascending: true)
      .order('created_at', ascending: false);
  return (rows as List)
      .map((row) => PaidAd.fromMap(Map<String, dynamic>.from(row)))
      .toList();
}

Future<String> savePaidAd({
  String? id,
  required String title,
  String? description,
  String? imageUrl,
  required String targetUrl,
  required String platform,
  required int sortOrder,
  required bool isActive,
  DateTime? startsAt,
  DateTime? endsAt,
}) async {
  final payload = <String, dynamic>{
    'title': title.trim(),
    'description': description?.trim().isEmpty == true
        ? null
        : description?.trim(),
    'image_url': imageUrl?.trim().isEmpty == true ? null : imageUrl?.trim(),
    'target_url': targetUrl.trim(),
    'platform': platform,
    'sort_order': sortOrder,
    'is_active': isActive,
    'starts_at': startsAt?.toUtc().toIso8601String(),
    'ends_at': endsAt?.toUtc().toIso8601String(),
  };
  if (id != null) {
    final existing = await supabase
        .from('paid_ads')
        .select('image_url')
        .eq('id', id)
        .maybeSingle();
    await supabase.from('paid_ads').update(payload).eq('id', id);
    final oldImageUrl = existing?['image_url'] as String?;
    final newImageUrl = payload['image_url'] as String?;
    if (oldImageUrl != null && oldImageUrl != newImageUrl) {
      try {
        await deletePropertyImages([oldImageUrl]);
      } catch (_) {}
    }
    return id;
  }
  final row = await supabase
      .from('paid_ads')
      .insert(payload)
      .select('id')
      .single();
  return row['id'] as String;
}

Future<void> deletePaidAd(String id) async {
  final existing = await supabase
      .from('paid_ads')
      .select('image_url')
      .eq('id', id)
      .maybeSingle();
  await supabase.from('paid_ads').delete().eq('id', id);
  final imageUrl = existing?['image_url'] as String?;
  if (imageUrl != null) {
    try {
      await deletePropertyImages([imageUrl]);
    } catch (_) {}
  }
}

Future<void> recordPaidAdClick(String id) async {
  await supabase.rpc('record_paid_ad_click', params: {'p_ad_id': id});
}

Future<String> uploadPaidAdImage(XFile file) async {
  return _uploadOptimizedImage(file, 'paid-ads');
}
