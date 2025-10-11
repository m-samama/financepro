import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_exif_rotation/flutter_exif_rotation.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:logger/logger.dart';

/// Robust profile image picker and upload service
/// Handles permissions, compression, orientation, and upload with progress
class ProfileImageService {
  static final _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: true,
      printEmojis: true,
    ),
  );

  /// Check current permission status without requesting
  static Future<PermissionStatus> checkPermissionStatus() async {
    return await Permission.photos.status;
  }

  /// Request photo library permissions
  /// Returns the permission status after request
  static Future<PermissionStatus> requestPermissions() async {
    _logger.i('🔐 Requesting photo library permissions...');
    final status = await Permission.photos.request();
    
    if (status.isGranted) {
      _logger.i('✅ Photo permission granted (Full Access)');
    } else if (status.isLimited) {
      _logger.w('⚠️ Photo permission limited (iOS 14+)');
    } else if (status.isDenied) {
      _logger.w('❌ Photo permission denied');
    } else if (status.isPermanentlyDenied) {
      _logger.e('🚫 Photo permission permanently denied');
    }
    
    return status;
  }

  /// Check and request photo library permissions
  /// Throws PermissionDeniedException if denied
  static Future<PermissionStatus> ensurePermissions() async {
    // First check current status
    final currentStatus = await checkPermissionStatus();
    
    // If already granted or limited, return current status
    if (currentStatus.isGranted || currentStatus.isLimited) {
      _logger.i('📸 Photo permission already granted: $currentStatus');
      return currentStatus;
    }
    
    // If permanently denied, don't request again
    if (currentStatus.isPermanentlyDenied) {
      _logger.e('🚫 Photo permission permanently denied');
      throw PermissionDeniedException('Photo access is disabled. Please enable it in Settings.');
    }
    
    // Request permission
    return await requestPermissions();
  }

  /// Open app settings for permission management
  static Future<bool> openPhotoSettings() async {
    _logger.i('📱 Opening app settings for photo permissions...');
    final opened = await openAppSettings();
    if (opened) {
      _logger.i('✅ App settings opened successfully');
    } else {
      _logger.w('⚠️ Failed to open app settings');
    }
    return opened;
  }

  /// Pick, process, and upload profile image
  static Future<String?> pickProcessAndUploadImage({
    required String userId,
    required ImageSource source,
    required void Function(double progress) onProgress,
  }) async {
    final operationId = const Uuid().v4();
    _logger.i('[$operationId] 🎯 Starting profile image flow: user=$userId, source=$source');

    try {
      // Pick image - image_picker will automatically show iOS system permission dialog if needed
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 85,
      );
      
      if (picked == null) {
        _logger.i('[$operationId] ⚠️ User cancelled image selection');
        return null;
      }

      final fileSize = await picked.length();
      _logger.i('[$operationId] ✅ Picked image: ${picked.path}, size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');

      // Step 1: Process image in isolate (orientation fix + compression)
      onProgress(0.1);
      final processedBytes = await compute(_processImageBytes, picked.path);
      
      if (processedBytes == null) {
        throw ImageProcessingException('Failed to process image');
      }

      _logger.i('[$operationId] ✅ Processed image: ${(processedBytes.length / 1024).toStringAsFixed(2)} KB');
      onProgress(0.3);

      // Step 2: Save to temporary file
      final tmpDir = await getTemporaryDirectory();
      final filename = '${const Uuid().v4()}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final tmpFile = File('${tmpDir.path}/$filename');
      await tmpFile.writeAsBytes(processedBytes);
      
      _logger.i('[$operationId] 💾 Saved to temp: ${tmpFile.path}');
      onProgress(0.4);

      // Step 3: Upload to Firebase Storage with progress
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images/$userId/$filename');

      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'operationId': operationId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      final uploadTask = storageRef.putFile(tmpFile, metadata);

      // Listen to upload progress
      uploadTask.snapshotEvents.listen((snapshot) {
        final progress = snapshot.bytesTransferred / snapshot.totalBytes;
        final progressPercent = 0.4 + (progress * 0.6); // Scale to 40-100%
        _logger.d('[$operationId] ⬆️ Upload progress: ${(progress * 100).toStringAsFixed(1)}%');
        onProgress(progressPercent);
      });

      // Wait for upload to complete
      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();

      _logger.i('[$operationId] ✅ Upload complete! URL: $downloadUrl');
      onProgress(1.0);

      // Step 4: Cleanup temp file
      try {
        await tmpFile.delete();
        _logger.d('[$operationId] 🗑️ Cleaned up temp file');
      } catch (e) {
        _logger.w('[$operationId] ⚠️ Could not delete temp file: $e');
      }

      return downloadUrl;
      
    } on PermissionDeniedException catch (e) {
      _logger.e('[$operationId] ❌ Permission error: $e');
      rethrow;
    } on ImageProcessingException catch (e) {
      _logger.e('[$operationId] ❌ Processing error: $e');
      rethrow;
    } on FirebaseException catch (e) {
      _logger.e('[$operationId] ❌ Firebase error: ${e.code} - ${e.message}');
      throw UploadException('Upload failed: ${e.message}');
    } catch (e, stackTrace) {
      _logger.e('[$operationId] ❌ Unexpected error', error: e, stackTrace: stackTrace);
      throw ProfileImageException('Failed to process profile image: $e');
    }
  }

  /// Process image in isolate - fix orientation and compress
  /// This is a top-level function so it can be used with compute()
  static Future<Uint8List?> _processImageBytes(String path) async {
    try {
      // Step 1: Fix EXIF orientation
      File rotatedFile;
      try {
        rotatedFile = await FlutterExifRotation.rotateImage(path: path);
      } catch (e) {
        // If rotation fails, use original
        rotatedFile = File(path);
      }

      // Step 2: Compress image
      final compressed = await FlutterImageCompress.compressWithFile(
        rotatedFile.path,
        quality: 80,
        minWidth: 1280,
        minHeight: 1280,
        keepExif: false,
      );

      return compressed != null ? Uint8List.fromList(compressed) : null;
    } catch (e) {
      // Log error but don't crash - return null to signal failure
      print('Error processing image in isolate: $e');
      return null;
    }
  }

  /// Open app settings for permission management
  static Future<bool> openAppSettings() async {
    return await openAppSettings();
  }
}

// Custom exceptions for better error handling
class PermissionDeniedException implements Exception {
  final String message;
  PermissionDeniedException(this.message);
  @override
  String toString() => message;
}

class ImageProcessingException implements Exception {
  final String message;
  ImageProcessingException(this.message);
  @override
  String toString() => message;
}

class UploadException implements Exception {
  final String message;
  UploadException(this.message);
  @override
  String toString() => message;
}

class ProfileImageException implements Exception {
  final String message;
  ProfileImageException(this.message);
  @override
  String toString() => message;
}

