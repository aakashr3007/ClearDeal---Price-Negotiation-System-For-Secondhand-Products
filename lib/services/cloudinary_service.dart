import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CloudinaryService extends ChangeNotifier {
  final String _cloudName;
  final String _uploadPreset;
  bool _isInitialized = false;
  String _error = '';

  CloudinaryService({
    required String cloudName,
    required String uploadPreset,
  }) : _cloudName = cloudName, _uploadPreset = uploadPreset {
    _initialize();
  }

  void _initialize() {
    if (_cloudName.isEmpty || _uploadPreset.isEmpty) {
      _error = 'Missing Cloudinary credentials. Please check your .env file.';
      print('❌ Cloudinary: $_error');
      return;
    }
    
    _isInitialized = true;
    print('✅ Cloudinary initialized: $_cloudName');
  }

  bool get isInitialized => _isInitialized;
  String get error => _error;

  // Upload single image
  Future<String?> uploadImage(XFile imageFile, {String? folder}) async {
    if (!_isInitialized) {
      throw Exception('Cloudinary not initialized: $_error');
    }

    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/doe8wrymc/image/upload');
      final request = http.MultipartRequest('POST', uri);
      
      final file = await http.MultipartFile.fromPath('file', imageFile.path);
      request.files.add(file);
      request.fields['upload_preset'] = _uploadPreset;
      
      if (folder != null) {
        request.fields['folder'] = folder;
      }

      final response = await request.send();
      final responseData = await http.Response.fromStream(response);
      
      if (response.statusCode == 200) {
        final jsonData = jsonDecode(responseData.body);
        return jsonData['secure_url']; // Return HTTPS URL
      } else {
        throw Exception('Upload failed: ${responseData.body}');
      }
    } catch (e) {
      print('❌ Upload error: $e');
      rethrow;
    }
  }

  // Upload multiple images - FIXED: removed duplicate parameter
  Future<List<String>> uploadMultipleImages({
    required List<XFile> imageFiles,
    String? folder,
  }) async {
    if (!_isInitialized) {
      throw Exception('Cloudinary not initialized: $_error');
    }

    final List<String> urls = [];
    for (int i = 0; i < imageFiles.length; i++) {
      try {
        final url = await uploadImage(imageFiles[i], folder: folder);
        if (url != null) {
          urls.add(url);
        }
      } catch (e) {
        print('❌ Error uploading image $i: $e');
        // Continue with other images even if one fails
      }
    }
    return urls;
  }

  // Extract public ID from Cloudinary URL
  String? extractPublicId(String url) {
    try {
      final RegExp regExp = RegExp(r'\/upload\/(?:v\d+\/)?(?:.+\/)?(.+)\.[a-zA-Z]+$');
      final match = regExp.firstMatch(url);
      return match?.group(1);
    } catch (e) {
      return null;
    }
  }

  // Get optimized image URL
  String getOptimizedImageUrl(String publicId, {
    int width = 300,
    int height = 300,
    String crop = 'fill',
  }) {
    if (!_isInitialized) {
      return 'https://res.cloudinary.com/doe8wrymc/image/upload/$publicId';
    }
    return 'https://res.cloudinary.com/doe8wrymc/image/upload/c_$crop,w_$width,h_$height/$publicId';
  }
}