import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http_parser/http_parser.dart';
import '../kyc_api_error.dart';

class KycRemoteDataSource {
  final Dio _dio;
  KycRemoteDataSource(this._dio);

  static const int maxFileBytes = 8 * 1024 * 1024; // 8 MB backend limit

  Future<void> submitKyc({
    required Map<String, String> fields,
    File? pan,
    File? aadhaar,
    File? selfie,
    File? document,
  }) {
    return guardKycApi(() async {
      final idType = (fields['idType'] ?? 'aadhaar').toLowerCase();
      final primaryFile = idType == 'pan' ? (pan ?? document) : (aadhaar ?? document);

      final formData = FormData();

      // Add all string fields
      fields.forEach((key, value) {
        if (value.isNotEmpty) {
          formData.fields.add(MapEntry(key, value));
        }
      });

      // Add PAN card file
      if (pan != null && await pan.exists()) {
        final multi = await _toMultipartFile(pan, defaultName: 'pan_card.jpg');
        formData.files.add(MapEntry('pan', multi));
      }

      // Add Aadhaar card file
      if (aadhaar != null && await aadhaar.exists()) {
        final multi = await _toMultipartFile(aadhaar, defaultName: 'aadhaar_card.jpg');
        formData.files.add(MapEntry('aadhaar', multi));
      }

      // Add Selfie photo (strictly image format)
      if (selfie != null && await selfie.exists()) {
        final multi = await _toMultipartFile(selfie, defaultName: 'selfie.jpg', isImageOnly: true);
        formData.files.add(MapEntry('selfie', multi));
      }

      // Add primary document fallback
      final docToUpload = document ?? primaryFile;
      if (docToUpload != null && await docToUpload.exists()) {
        final multi = await _toMultipartFile(docToUpload, defaultName: 'document.jpg');
        formData.files.add(MapEntry('document', multi));
      }

      await _dio.post(
        '/kyc/submit',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );
    });
  }

  Future<Map<String, dynamic>> fetchKycStatusRaw() {
    return guardKycApi(() async {
      final response = await _dio.get('/kyc/status');
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return <String, dynamic>{};
    });
  }

  Future<MultipartFile> _toMultipartFile(
    File file, {
    required String defaultName,
    bool isImageOnly = false,
  }) async {
    final length = await file.length();
    if (length > maxFileBytes) {
      final rawName = file.path.split(RegExp(r'[/\\]')).last;
      throw KycApiException(
        'The file "$rawName" is ${(length / (1024 * 1024)).toStringAsFixed(1)} MB. '
        'Maximum allowed file size is 8 MB.',
      );
    }

    final rawName = file.path.split(RegExp(r'[/\\]')).last;
    var fileName = rawName.isNotEmpty ? rawName : defaultName;

    final lower = fileName.toLowerCase();
    MediaType mediaType;
    if (lower.endsWith('.png')) {
      mediaType = MediaType('image', 'png');
    } else if (lower.endsWith('.webp')) {
      mediaType = MediaType('image', 'webp');
    } else if (lower.endsWith('.pdf') && !isImageOnly) {
      mediaType = MediaType('application', 'pdf');
    } else {
      mediaType = MediaType('image', 'jpeg');
      if (!lower.endsWith('.jpg') && !lower.endsWith('.jpeg')) {
        fileName = '$fileName.jpg';
      }
    }

    return MultipartFile.fromFile(
      file.path,
      filename: fileName,
      contentType: mediaType,
    );
  }
}

final kycRemoteDataSourceProvider = Provider<KycRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return KycRemoteDataSource(dio);
});
