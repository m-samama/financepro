import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' as permission_handler;
import 'package:path_provider/path_provider.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_exif_rotation/flutter_exif_rotation.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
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
  static Future<permission_handler.PermissionStatus> checkPermissionStatus() async {
    return await permission_handler.Permission.photos.status;
  }

  /// Request photo library permissions
  /// Returns the permission status after request
  static Future<permission_handler.PermissionStatus> requestPermissions() async {
    _logger.i('🔐 Requesting photo library permissions...');
    final status = await permission_handler.Permission.photos.request();
    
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
  static Future<permission_handler.PermissionStatus> ensurePermissions() async {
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
    final opened = await permission_handler.openAppSettings();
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
      ).timeout(
        const Duration(seconds: 60),
        onTimeout: () => throw ImageProcessingException('Image selection timed out'),
      );
      
      if (picked == null) {
        _logger.i('[$operationId] ⚠️ User cancelled image selection');
        return null;
      }

      final fileSize = await picked.length();
      _logger.i('[$operationId] ✅ Picked image: ${picked.path}, size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');

      // Step 1: Process image ON MAIN ISOLATE (platform channels can't run in compute isolate)
      // Fix orientation and compress - these are async operations that won't block UI
      onProgress(0.1);
      
      // Allow UI to update
      await Future.delayed(const Duration(milliseconds: 50));
      
      try {
        // Fix EXIF orientation first with timeout
        _logger.d('[$operationId] Rotating image to fix EXIF orientation...');
        File rotatedFile;
        try {
          rotatedFile = await FlutterExifRotation.rotateImage(path: picked.path).timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              _logger.w('[$operationId] ⚠️ EXIF rotation timed out (using original)');
              return File(picked.path);
            },
          );
          _logger.d('[$operationId] ✅ Image rotated successfully');
        } catch (e) {
          _logger.w('[$operationId] ⚠️ EXIF rotation failed (using original): $e');
          rotatedFile = File(picked.path);
        }
        
        onProgress(0.15);
        await Future.delayed(const Duration(milliseconds: 50)); // Allow UI update
        
        // Compress image with timeout
        _logger.d('[$operationId] Compressing image...');
        final compressedBytes = await FlutterImageCompress.compressWithFile(
          rotatedFile.path,
          quality: 80,
          minWidth: 1280,
          minHeight: 1280,
          keepExif: false,
        ).timeout(
          const Duration(seconds: 30),
          onTimeout: () => throw ImageProcessingException('Image compression timed out. The image may be too large.'),
        );
        
        if (compressedBytes == null || compressedBytes.isEmpty) {
          throw ImageProcessingException('Compression returned empty bytes');
        }
        
        final processedBytes = Uint8List.fromList(compressedBytes);
        _logger.i('[$operationId] ✅ Processed image: ${(processedBytes.length / 1024).toStringAsFixed(2)} KB');
        onProgress(0.3);
        await Future.delayed(const Duration(milliseconds: 50)); // Allow UI update
        
          // Step 2: Save to temporary file with timeout
        final tmpDir = await getTemporaryDirectory();
        final filename = '${const Uuid().v4()}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final tmpFile = File('${tmpDir.path}/$filename');
        await tmpFile.writeAsBytes(processedBytes, flush: true).timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw ImageProcessingException('Failed to save image to temporary storage'),
        );
        
        _logger.i('[$operationId] 💾 Saved to temp: ${tmpFile.path}');
        onProgress(0.4);
        await Future.delayed(const Duration(milliseconds: 50)); // Allow UI update

          // Step 3: Upload to Firebase Storage with progress and robust error handling
        final storagePath = 'profile_images/$userId/$filename';
        final storageRef = FirebaseStorage.instance
            .ref()
            .child(storagePath);

        _logger.i('[$operationId] Starting upload to $storagePath');
        
        // Verify user is authenticated (important for storage rules)
        try {
          final currentUser = fb_auth.FirebaseAuth.instance.currentUser;
          _logger.d('[$operationId] Current user: ${currentUser?.uid ?? "null"}, uploading for userId: $userId');
          if (currentUser == null) {
            _logger.w('[$operationId] ⚠️ User not authenticated - upload may fail due to storage rules');
          }
        } catch (e) {
          _logger.w('[$operationId] ⚠️ Could not verify auth status: $e');
        }

        final metadata = SettableMetadata(
          contentType: 'image/jpeg',
          customMetadata: {
            'operationId': operationId,
            'uploadedAt': DateTime.now().toIso8601String(),
          },
        );

        final uploadTask = storageRef.putFile(tmpFile, metadata);

        // Listen to upload progress and state changes
        uploadTask.snapshotEvents.listen((snapshot) {
          final bytes = snapshot.bytesTransferred;
          final total = snapshot.totalBytes ?? 1;
          final progress = (bytes / total).clamp(0.0, 1.0);
          final progressPercent = 0.4 + (progress * 0.6); // Scale to 40-100%
          
          _logger.d('[$operationId] ⬆️ Upload state=${snapshot.state}, progress=${(progress * 100).toStringAsFixed(1)}%, bytes=$bytes/$total');
          onProgress(progressPercent);
        }, onError: (e) {
          _logger.e('[$operationId] ❌ Upload stream error: $e');
        });

        // Wait for upload to complete and handle errors with timeout
        TaskSnapshot snapshot;
        try {
          snapshot = await uploadTask.timeout(
            const Duration(seconds: 120), // 2 minutes for upload
            onTimeout: () => throw UploadException('Upload timed out. Please check your internet connection and try again.'),
          );
          _logger.i('[$operationId] ✅ Upload completed. state=${snapshot.state}, bytes=${snapshot.bytesTransferred}/${snapshot.totalBytes}');
        } on FirebaseException catch (e) {
          _logger.e('[$operationId] ❌ Firebase Storage upload failed: code=${e.code}, message=${e.message}');
          if (e.code == 'permission-denied') {
            throw UploadException('Upload failed: Permission denied. Check Firebase Storage rules and ensure you are signed in.');
          } else if (e.code == 'unauthenticated') {
            throw UploadException('Upload failed: Not authenticated. Please sign in and try again.');
          } else {
            throw UploadException('Upload failed: ${e.code} - ${e.message}');
          }
        } catch (e) {
          _logger.e('[$operationId] ❌ Unknown upload failure: $e');
          throw UploadException('Upload failed: ${e.toString()}');
        }

        // Get download URL with retry logic (handles eventual consistency issues)
        const int maxAttempts = 3;
        int attempt = 0;
        String? downloadUrl;
        
        while (attempt < maxAttempts) {
          attempt++;
          try {
            _logger.d('[$operationId] Attempting to get download URL (attempt $attempt/$maxAttempts)...');
            downloadUrl = await storageRef.getDownloadURL();
            _logger.i('[$operationId] ✅ Got download URL: $downloadUrl');
            break; // Success!
          } on FirebaseException catch (e) {
            _logger.e('[$operationId] ❌ getDownloadURL attempt $attempt failed: code=${e.code}, message=${e.message}');
            
            if (e.code == 'object-not-found') {
              // Object doesn't exist - wait and retry (could be eventual consistency)
              if (attempt < maxAttempts) {
                final delayMs = 300 * attempt;
                _logger.w('[$operationId] ⚠️ Object not found, retrying after ${delayMs}ms...');
                await Future.delayed(Duration(milliseconds: delayMs));
                continue;
              } else {
                _logger.e('[$operationId] ❌ Object still not found after $maxAttempts attempts');
                throw UploadException(
                  'Failed to get download URL: Object not found after upload. '
                  'This usually means Firebase Storage rules blocked the write. '
                  'Check Firebase Console → Storage → Rules and ensure authenticated users can write to profile_images/{userId}/'
                );
              }
            } else {
              // Other Firebase errors
              throw UploadException('Failed to get download URL: ${e.code} - ${e.message}');
            }
          } catch (e) {
            _logger.e('[$operationId] ❌ getDownloadURL unexpected error: $e');
            if (attempt < maxAttempts) {
              await Future.delayed(Duration(milliseconds: 200 * attempt));
            } else {
              throw UploadException('Failed to get download URL: ${e.toString()}');
            }
          }
        }

        if (downloadUrl == null || downloadUrl.isEmpty) {
          throw UploadException('Failed to obtain download URL after $maxAttempts attempts');
        }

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
      } catch (e) {
        _logger.e('[$operationId] ❌ Image processing failed: $e');
        throw ImageProcessingException('Failed to process image: $e');
      }
      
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

