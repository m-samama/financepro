import 'dart:io';
import 'dart:convert';
// import 'package:image_picker/image_picker.dart';  // Temporarily disabled due to Xcode 16 issues
import 'package:flutter/material.dart';
// Removed permission_handler import - no longer needed for photo access

class ImagePickerService {
  // static final ImagePicker _picker = ImagePicker();  // Temporarily disabled

  // Note: No longer need manual permission requests for photo access
  // Android Photo Picker (API 33+) and image_picker plugin handle permissions automatically

  // Take photo using camera
  // Note: Camera permission is still required and handled by the system
  static Future<File?> takePhoto(BuildContext context) async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 512,
        maxHeight: 512,
      );
      
      if (photo != null) {
        return File(photo.path);
      }
      return null;
    } catch (e) {
      print('Error taking photo: $e');
      // Handle camera permission denial gracefully
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to access camera. Please check permissions.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return null;
    }
  }

  // Pick image from gallery
  // Note: Uses Android Photo Picker (API 33+) or system picker (older versions)
  // No manual permissions required - handled automatically by the plugin
  static Future<File?> pickFromGallery(BuildContext context) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 512,
        maxHeight: 512,
      );
      
      if (image != null) {
        return File(image.path);
      }
      return null;
    } catch (e) {
      print('Error picking image from gallery: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to access photos. Please try again.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return null;
    }
  }

  // Show image source selection dialog
  // Updated to work with Android Photo Picker
  static Future<File?> showImageSourceDialog(BuildContext context) async {
    return showDialog<File?>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Select Image Source'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.camera_alt),
                title: Text('Camera'),
                subtitle: Text('Take a new photo'),
                onTap: () async {
                  Navigator.pop(context);
                  final file = await takePhoto(context);
                  if (file != null && context.mounted) {
                    Navigator.pop(context, file);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library),
                title: Text('Gallery'),
                subtitle: Text('Choose from photos'),
                onTap: () async {
                  Navigator.pop(context);
                  final file = await pickFromGallery(context);
                  if (file != null && context.mounted) {
                    Navigator.pop(context, file);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  // Convert file to base64 string (for storage/transmission)
  static Future<String?> fileToBase64(File file) async {
    try {
      final bytes = await file.readAsBytes();
      return base64Encode(bytes);
    } catch (e) {
      print('Error converting file to base64: $e');
      return null;
    }
  }

  // Convert base64 string back to file
  static File? base64ToFile(String base64String, String fileName) {
    try {
      final bytes = base64Decode(base64String);
      final tempDir = Directory.systemTemp;
      final file = File('${tempDir.path}/$fileName');
      file.writeAsBytesSync(bytes);
      return file;
    } catch (e) {
      print('Error converting base64 to file: $e');
      return null;
    }
  }
}
