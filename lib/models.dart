import 'package:intl/intl.dart';

enum DealType { sale, rent }

enum ReactionType { like, favorite, emoji }

class Property {
  const Property({
    required this.id,
    required this.title,
    required this.price,
    this.currency = 'syp',
    this.priceLabel,
    required this.city,
    required this.area,
    required this.rooms,
    required this.type,
    required this.description,
    required this.images,
    required this.sold,
    required this.contactPhone,
    this.propertyType = 'apartment',
    this.latitude,
    this.longitude,
    this.isFeatured = false,
    this.oldPrice,
    this.viewsCount = 0,
    this.isPublished = true,
    this.isDemo = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final num price;
  final String currency;
  final String? priceLabel;
  final String? city;
  final num? area;
  final int? rooms;
  final DealType type;
  final String? description;
  final List<String> images;
  final bool sold;
  final String? contactPhone;
  final String propertyType;
  final double? latitude;
  final double? longitude;
  final bool isFeatured;
  final num? oldPrice;
  final int viewsCount;
  final bool isPublished;
  final bool isDemo;
  final DateTime? createdAt;

  factory Property.fromMap(Map<String, dynamic> map) => Property(
    id: map['id'] as String,
    title: map['title'] as String? ?? '',
    price: map['price'] as num? ?? 0,
    // The app uses Syrian pounds exclusively, including legacy rows.
    currency: 'syp',
    priceLabel: map['price_label'] as String?,
    city: map['city'] as String?,
    area: map['area'] as num?,
    rooms: (map['rooms'] as num?)?.toInt(),
    type: map['type'] == 'rent' ? DealType.rent : DealType.sale,
    description: map['description'] as String?,
    images: List<String>.from(map['images'] as List? ?? const []),
    sold: map['sold'] as bool? ?? false,
    contactPhone: map['contact_phone'] as String?,
    propertyType: map['property_type'] as String? ?? 'apartment',
    latitude: (map['latitude'] as num?)?.toDouble(),
    longitude: (map['longitude'] as num?)?.toDouble(),
    isFeatured: map['is_featured'] as bool? ?? false,
    oldPrice: map['old_price'] as num?,
    viewsCount: (map['views_count'] as num?)?.toInt() ?? 0,
    isPublished: map['is_published'] as bool? ?? true,
    isDemo: map['is_demo'] as bool? ?? false,
    createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
  );
}

class PropertyReaction {
  const PropertyReaction({
    required this.id,
    required this.propertyId,
    required this.userId,
    required this.type,
    required this.emoji,
  });

  final String id;
  final String propertyId;
  final String userId;
  final ReactionType type;
  final String? emoji;

  factory PropertyReaction.fromMap(Map<String, dynamic> map) =>
      PropertyReaction(
        id: map['id'] as String,
        propertyId: map['property_id'] as String,
        userId: map['user_id'] as String,
        type: switch (map['reaction_type']) {
          'favorite' => ReactionType.favorite,
          'emoji' => ReactionType.emoji,
          _ => ReactionType.like,
        },
        emoji: map['emoji'] as String?,
      );
}

class PaidAd {
  const PaidAd({
    required this.id,
    required this.title,
    this.description,
    this.imageUrl,
    required this.targetUrl,
    required this.platform,
    this.sortOrder = 0,
    this.isActive = true,
    this.startsAt,
    this.endsAt,
    this.clicksCount = 0,
  });

  final String id;
  final String title;
  final String? description;
  final String? imageUrl;
  final String targetUrl;
  final String platform;
  final int sortOrder;
  final bool isActive;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int clicksCount;

  factory PaidAd.fromMap(Map<String, dynamic> map) => PaidAd(
    id: map['id'] as String,
    title: map['title'] as String? ?? '',
    description: map['description'] as String?,
    imageUrl: map['image_url'] as String?,
    targetUrl: map['target_url'] as String? ?? '',
    platform: map['platform'] as String? ?? 'other',
    sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    isActive: map['is_active'] as bool? ?? true,
    startsAt: DateTime.tryParse(map['starts_at'] as String? ?? ''),
    endsAt: DateTime.tryParse(map['ends_at'] as String? ?? ''),
    clicksCount: (map['clicks_count'] as num?)?.toInt() ?? 0,
  );
}

class PropertyComment {
  const PropertyComment({
    required this.id,
    required this.propertyId,
    required this.userId,
    required this.body,
    required this.createdAt,
    required this.status,
  });

  final String id;
  final String propertyId;
  final String userId;
  final String body;
  final DateTime? createdAt;
  final String status;

  factory PropertyComment.fromMap(Map<String, dynamic> map) => PropertyComment(
    id: map['id'] as String,
    propertyId: map['property_id'] as String,
    userId: map['user_id'] as String,
    body: map['body'] as String? ?? '',
    createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
    status: map['status'] as String? ?? 'visible',
  );
}

class AdminPropertyLike {
  const AdminPropertyLike({
    required this.reactionId,
    required this.propertyId,
    required this.propertyTitle,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.createdAt,
  });

  final String reactionId;
  final String propertyId;
  final String propertyTitle;
  final String userId;
  final String userName;
  final String? userEmail;
  final DateTime? createdAt;

  factory AdminPropertyLike.fromMap(Map<String, dynamic> map) =>
      AdminPropertyLike(
        reactionId: map['reaction_id'] as String,
        propertyId: map['property_id'] as String,
        propertyTitle: map['property_title'] as String? ?? 'منشور غير معروف',
        userId: map['user_id'] as String,
        userName: map['user_name'] as String? ?? 'مستخدم',
        userEmail: map['user_email'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      );
}

class CommentReport {
  const CommentReport({
    required this.id,
    required this.commentId,
    required this.reason,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String commentId;
  final String reason;
  final String status;
  final DateTime? createdAt;

  factory CommentReport.fromMap(Map<String, dynamic> map) => CommentReport(
    id: map['id'] as String,
    commentId: map['comment_id'] as String,
    reason: map['reason'] as String? ?? '',
    status: map['status'] as String? ?? 'open',
    createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
  );
}

class Profile {
  const Profile({required this.id, required this.fullName, required this.role});

  final String id;
  final String? fullName;
  final String role;

  bool get isAdmin => role == 'admin';

  factory Profile.fromMap(Map<String, dynamic> map) => Profile(
    id: map['id'] as String,
    fullName: map['full_name'] as String?,
    role: map['role'] as String? ?? 'user',
  );
}

String formatPrice(num price, [String currency = 'syp']) =>
    '${NumberFormat('#,##0', 'en_US').format(price)} ل.س';

String formatPropertyPrice(Property property) {
  final label = property.priceLabel?.trim();
  return label == null || label.isEmpty
      ? formatPrice(property.price, property.currency)
      : label;
}
