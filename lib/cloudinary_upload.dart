import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

const cloudinaryCloudName = String.fromEnvironment('CLOUDINARY_CLOUD_NAME');
const cloudinaryUploadPreset = String.fromEnvironment(
  'CLOUDINARY_UPLOAD_PRESET',
);

bool get cloudinaryIsConfigured =>
    cloudinaryCloudName.trim().isNotEmpty &&
    cloudinaryUploadPreset.trim().isNotEmpty;

/// Uploads using a Cloudinary unsigned preset. Never put an API secret here.
Future<String> uploadToCloudinary({
  required Uint8List bytes,
  required String filename,
  required String category,
}) async {
  if (!cloudinaryIsConfigured) {
    throw StateError('Cloudinary name and upload preset are required.');
  }

  final endpoint = Uri.https(
    'api.cloudinary.com',
    '/v1_1/$cloudinaryCloudName/image/upload',
  );
  final request = http.MultipartRequest('POST', endpoint)
    ..fields['upload_preset'] = cloudinaryUploadPreset
    ..fields['folder'] = 'aqarak/$category'
    ..files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
      ),
    );

  final response = await request.send();
  final body = await response.stream.bytesToString();
  if (response.statusCode < 200 || response.statusCode >= 300) {
    String message = 'HTTP ${response.statusCode}';
    try {
      final decoded = jsonDecode(body);
      message = decoded['error']?['message']?.toString() ?? message;
    } catch (_) {}
    throw Exception('Cloudinary upload failed: $message');
  }

  final data = jsonDecode(body) as Map<String, dynamic>;
  final secureUrl = data['secure_url'] as String?;
  if (secureUrl == null || !secureUrl.startsWith('https://')) {
    throw const FormatException('Cloudinary returned no secure image URL.');
  }
  return secureUrl;
}
