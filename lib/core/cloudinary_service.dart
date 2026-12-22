import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'constants.dart';

/// Uploads images to Cloudinary using an unsigned upload preset.
class CloudinaryService {
  CloudinaryService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri get _uploadUri => Uri.parse(
        'https://api.cloudinary.com/v1_1/${CloudinaryConfig.cloudName}/image/upload',
      );

  /// Uploads [file] to Cloudinary and returns its `secure_url`.
  /// Throws an [Exception] with a readable message if the upload fails.
  Future<String> uploadImage(XFile file, {String? folder}) async {
    final request = http.MultipartRequest('POST', _uploadUri)
      ..fields['upload_preset'] = CloudinaryConfig.uploadPreset;

    if (folder != null && folder.isNotEmpty) {
      request.fields['folder'] = folder;
    }

    final bytes = await file.readAsBytes();
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: file.name,
      ),
    );

    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final url = data['secure_url'] as String?;
      if (url != null && url.isNotEmpty) return url;
      throw Exception('Upload succeeded, but no image URL was returned.');
    }

    String message = 'Image upload failed (${response.statusCode}).';
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final err = data['error'];
      if (err is Map && err['message'] is String) {
        message = err['message'] as String;
      }
    } catch (_) {}
    throw Exception(message);
  }
}
