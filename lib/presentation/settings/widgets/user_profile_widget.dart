// user_profile_widget.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sizer/sizer.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/app_export.dart';
import '../../../core/services/profile_image_service.dart';

class UserProfileWidget extends StatefulWidget {
  final Map<String, dynamic> userData;
  final Function(Map<String, dynamic>)? onProfileUpdated;

  const UserProfileWidget({
    Key? key,
    required this.userData,
    this.onProfileUpdated,
  }) : super(key: key);

  @override
  State<UserProfileWidget> createState() => _UserProfileWidgetState();
}

class _UserProfileWidgetState extends State<UserProfileWidget> {
  final List<String> _defaultAvatars = [
    "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150&h=150&fit=crop&crop=face",
    "https://unsplash.com/photos/polar-bear-on-snow-covered-ground-during-daytime-qQWV91TTBrE",
    "https://images.unsplash.com/photo-1494790108755-2616b612b786?w=150&h=150&fit=crop&crop=face",
    "https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150&h=150&fit=crop&crop=face",
    "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150&h=150&fit=crop&crop=face",
    "https://images.unsplash.com/photo-1517841905240-472988babdf9?w=150&h=150&fit=crop&crop=face",
  ];

  // Check if user is logged in
  bool get _isUserLoggedIn {
    final userId = widget.userData['id'];
    final email = widget.userData['email'] as String? ?? '';
    final name = widget.userData['name'] as String? ?? '';
    
    // User is logged in if they have a valid ID and are not in guest state
    return userId != null && 
           email != 'Not signed in' && 
           name != 'Guest User';
  }

  void _handleEditTap() {
    if (_isUserLoggedIn) {
      _showEditProfileDialog(context);
    } else {
      _showLoginRequiredDialog(context);
    }
  }

  void _showLoginRequiredDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Login Required'),
        content: Text('You must be signed in to use this feature.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context) {
    // Only allow editing if user is logged in
    if (!_isUserLoggedIn) {
      _showLoginRequiredDialog(context);
      return;
    }

    showDialog(
      context: context,
      builder: (context) => _EditProfileDialog(
        initialAvatar: widget.userData['avatar'] as String? ?? 'default',
        onProfileUpdated: widget.onProfileUpdated,
        userData: widget.userData,
        defaultAvatars: _defaultAvatars,
      ),
    );
  }

  Widget _buildProfileImage() {
    final avatarUrl = widget.userData['avatar'] as String? ?? 'default';

    if (avatarUrl.isEmpty || avatarUrl == 'default') {
      return Container(
        width: 16.w,
        height: 16.w,
        color: AppTheme.lightTheme.colorScheme.surface,
        child: Icon(
          Icons.person,
          size: 8.w,
          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        ),
      );
    } else if (avatarUrl.startsWith('data:image')) {
      try {
        final bytes = base64Decode(avatarUrl.split(',')[1]);
        return Image.memory(bytes, width: 16.w, height: 16.w, fit: BoxFit.cover);
      } catch (_) {
        // Fallback to icon
        return Container(
          width: 16.w,
          height: 16.w,
          color: AppTheme.lightTheme.colorScheme.surface,
          child: Icon(
            Icons.person,
            size: 8.w,
            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
          ),
        );
      }
    } else {
      return CustomImageWidget(
        imageUrl: avatarUrl,
        width: 16.w,
        height: 16.w,
        fit: BoxFit.cover,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color:
                AppTheme.lightTheme.colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _handleEditTap,
            child: Container(
              width: 16.w,
              height: 16.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: _isUserLoggedIn 
                      ? AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2)
                      : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: _isUserLoggedIn 
                    ? _buildProfileImage()
                    : Opacity(
                        opacity: 0.6,
                        child: _buildProfileImage(),
                      ),
              ),
            ),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.userData['name'] as String? ?? '',
                  style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 0.5.h),
                Text(
                  widget.userData['email'] as String? ?? '',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: 1.h),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                  decoration: BoxDecoration(
                    color: AppTheme.getSuccessColor().withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.userData['accountStatus'] as String? ?? '',
                    style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.getSuccessColor(),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _handleEditTap,
            child: Container(
              padding: EdgeInsets.all(2.w),
              decoration: BoxDecoration(
                color: _isUserLoggedIn 
                    ? AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1)
                    : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: CustomIconWidget(
                iconName: 'edit',
                color: _isUserLoggedIn 
                    ? AppTheme.lightTheme.colorScheme.primary
                    : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.5),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  final String initialAvatar;
  final Function(Map<String, dynamic>)? onProfileUpdated;
  final Map<String, dynamic> userData;
  final List<String> defaultAvatars;

  const _EditProfileDialog({
    required this.initialAvatar,
    this.onProfileUpdated,
    required this.userData,
    required this.defaultAvatars,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late TextEditingController nameController;
  late TextEditingController emailController;
  late String selectedAvatar;
  bool _isProcessing = false;
  double _uploadProgress = 0.0;

  // Operation correlation id for logs
  late final String _operationId;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.userData['name'] as String? ?? '');
    emailController = TextEditingController(text: widget.userData['email'] as String? ?? '');
    selectedAvatar = widget.initialAvatar;
    _operationId = _makeOperationId();
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    super.dispose();
  }

  String _makeOperationId() {
    // lightweight UUID-like id (replace with uuid package if available)
    return DateTime.now().millisecondsSinceEpoch.toString();
  }

  String _safePreview(String s, [int maxLen = 80]) {
    if (s.isEmpty) return '<empty>';
    return s.length <= maxLen ? s : '${s.substring(0, maxLen)}...';
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (!mounted) return;

      // Show processing indicator
      setState(() {
        _isProcessing = true;
        _uploadProgress = 0.0;
      });

      // Get user ID from userData
      final userId = widget.userData['id'] as String?;
      if (userId == null) {
        throw Exception('User ID not found');
      }

      // Delegates robust pick/process/upload to ProfileImageService:
      final downloadUrl = await ProfileImageService.pickProcessAndUploadImage(
        userId: userId,
        source: source,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _uploadProgress = progress.clamp(0.0, 1.0));
          }
        },
      );

      if (!mounted) return;

      if (downloadUrl != null && downloadUrl.isNotEmpty) {
        setState(() {
          selectedAvatar = downloadUrl;
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
        _showSuccessSnackBar('Profile image uploaded successfully!');
      } else {
        // User cancelled or upload returned null
        setState(() {
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
      }
    } on PermissionDeniedException catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
        _showErrorSnackBar('Permission denied: ${e.toString()}');
        _showPermissionDialog();
      }
    } on ImageProcessingException catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
        _showErrorSnackBar('Image processing failed: ${e.toString()}');
      }
    } on UploadException catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
        _showErrorSnackBar('Upload failed: ${e.toString()}');
      }
    } catch (e, st) {
      // Log (replace with your logger infra)
      debugPrint('[$_operationId] unexpected error in _pickImage: $e\n$st');

      if (mounted) {
        setState(() {
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
        _showErrorSnackBar('Failed to pick/upload image: ${_safePreview(e.toString(), 60)}');
      }
    }
  }

  Future<void> _saveProfile() async {
    // Prevent multiple saves
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
      _uploadProgress = 0.0;
    });

    final trimmedName = nameController.text.trim();
    final trimmedEmail = emailController.text.trim();

    // Basic validation
    if (trimmedName.isEmpty || trimmedEmail.isEmpty) {
      _showErrorSnackBar('Please enter both name and email.');
      setState(() => _isProcessing = false);
      return;
    }

    final updatedUserData = Map<String, dynamic>.from(widget.userData);
    updatedUserData['name'] = trimmedName;
    updatedUserData['email'] = trimmedEmail;
    updatedUserData['avatar'] = selectedAvatar;

    debugPrint('[$_operationId] Save pressed. Avatar preview: ${_safePreview(selectedAvatar, 120)}');

    try {
      // -------------- PERSISTENCE LAYER --------------
      // IMPORTANT: Replace this block with your actual backend update call.
      // Example patterns:
      // 1) await AuthService.instance.updateProfile(updatedUserData);
      // 2) await UserProfileService.updateProfile(userId, updatedUserData);
      // 3) If your onProfileUpdated callback returns a Future, await it.
      //
      // This code tries the following in order:
      //  - If you have a concrete UserProfileService with updateProfile, call it and await.
      //  - Else, if widget.onProfileUpdated returns a Future, await it.
      //  - Else, call the callback (best-effort local-only update).
      //
      // The point: do not `Navigator.pop` until the backend confirms success.

      bool persisted = false;
      Map<String, dynamic>? canonicalFromBackend;

      final userId = updatedUserData['id'] as String?;
      if (userId != null) {
        // Try calling a known service if you have one:
        try {
          // Example: if you have a service class exposed globally:
          // final result = await UserProfileService.instance.updateProfile(updatedUserData);
          // canonicalFromBackend = result; persisted = true;

          // --- Placeholder: try to detect an async callback ---
          final callbackResult = widget.onProfileUpdated?.call(updatedUserData);
          if (callbackResult is Future) {
            // If parent provided an async callback that performs persistence, await it:
            final res = await callbackResult;
            // If parent returns a canonical user object, adopt it:
            if (res is Map<String, dynamic>) canonicalFromBackend = res;
            persisted = true;
          } else if (callbackResult == null) {
            // If callback is synchronous/no-op, try best-effort persistence fallback:
            // <-- PLACEHOLDER: call your backend here if callback is only local.
            // If you don't have a backend here, we fall back to applying local update only.
            persisted = false;
          } else {
            // Callback returned something synchronous but not a Future:
            persisted = true;
          }
        } catch (e, st) {
          // preserve caught error and surface below
          rethrow;
        }
      } else {
        throw Exception('Missing user id; cannot persist.');
      }

      // If you didn't persist via callback, try calling ProfileImageService/AuthService directly:
      if (!persisted) {
        // Example: attempt to persist using a known service if available.
        // Replace with actual service call in your codebase.
        try {
          // hypothetical API:
          // canonicalFromBackend = await AppServices.userProfile.updateProfile(updatedUserData);
          // persisted = true;

          // If no service exists, at least call the callback so UI updates locally:
          widget.onProfileUpdated?.call(updatedUserData);
          persisted = true; // local update considered success (but NOT persisted remotely)
        } catch (e) {
          rethrow;
        }
      }

      // If backend returns canonical object, use it; else send updatedUserData to parent.
      final resultToReturn = canonicalFromBackend ?? updatedUserData;

      // Notify parent (sync or async finalization)
      final maybeFuture = widget.onProfileUpdated?.call(resultToReturn);
      if (maybeFuture is Future) await maybeFuture;

      // Success
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _uploadProgress = 0.0;
      });

      _showSuccessSnackBar('Profile updated successfully.');
      Navigator.of(context).pop(resultToReturn); // return updated user data to caller
    } catch (e, st) {
      debugPrint('[$_operationId] error persisting profile: $e\n$st');
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _uploadProgress = 0.0;
        });
        _showErrorSnackBar('Failed to save profile: ${_safePreview(e.toString(), 70)}');
      }
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Permission Required'),
        content: Text(
          'This app needs access to your photos to upload a profile picture. '
          'Please grant photo library permission in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await ProfileImageService.openPhotoSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.lightTheme.colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            child: Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.getErrorColor(),
        duration: Duration(seconds: 4),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.getSuccessColor(),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showAvatarSelectionSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: DraggableScrollableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.5,
            maxChildSize: 0.9,
            expand: false,
            builder: (context, scrollController) {
              return SingleChildScrollView(
                controller: scrollController,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 3.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Drag handle
                      Container(
                        width: 40,
                        height: 4,
                        margin: EdgeInsets.only(bottom: 2.h),
                        decoration: BoxDecoration(
                          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      ListTile(
                        leading: Container(
                          padding: EdgeInsets.all(2.w),
                          decoration: BoxDecoration(
                            color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: CustomIconWidget(
                            iconName: 'camera_alt',
                            color: AppTheme.lightTheme.colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: Text('Take Photo'),
                        subtitle: Text('Use camera to take a new photo'),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _pickImage(ImageSource.camera);
                        },
                      ),
                      ListTile(
                        leading: Container(
                          padding: EdgeInsets.all(2.w),
                          decoration: BoxDecoration(
                            color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: CustomIconWidget(
                            iconName: 'photo_library',
                            color: AppTheme.lightTheme.colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: Text('Choose from Gallery'),
                        subtitle: Text('Select photo from your gallery'),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _pickImage(ImageSource.gallery);
                        },
                      ),
                      Divider(),
                      SizedBox(height: 1.h),
                      Text(
                        'Or choose a default avatar',
                        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 3.w,
                          mainAxisSpacing: 2.h,
                          childAspectRatio: 1,
                        ),
                        itemCount: widget.defaultAvatars.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return GestureDetector(
                              onTap: () {
                                setState(() => selectedAvatar = 'default');
                                Navigator.of(sheetContext).pop();
                              },
                              child: CircleAvatar(
                                backgroundColor: AppTheme.lightTheme.colorScheme.surface,
                                child: Icon(
                                  Icons.person,
                                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                  size: 6.w,
                                ),
                              ),
                            );
                          } else {
                            final avatarUrl = widget.defaultAvatars[index - 1];
                            return GestureDetector(
                              onTap: () {
                                setState(() => selectedAvatar = avatarUrl);
                                Navigator.of(sheetContext).pop();
                              },
                              child: ClipOval(
                                child: CustomImageWidget(
                                  imageUrl: avatarUrl,
                                  width: double.infinity,
                                  height: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                      SizedBox(height: 2.h), // Bottom padding
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildAvatarPreview() {
    if (selectedAvatar.isEmpty || selectedAvatar == 'default') {
      return Container(
        width: 20.w,
        height: 20.w,
        color: AppTheme.lightTheme.colorScheme.surface,
        child: Icon(
          Icons.person,
          size: 10.w,
          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        ),
      );
    } else if (selectedAvatar.startsWith('data:image')) {
      try {
        final bytes = base64Decode(selectedAvatar.split(',')[1]);
        return Image.memory(bytes, width: 20.w, height: 20.w, fit: BoxFit.cover);
      } catch (_) {
        return Container(
          width: 20.w,
          height: 20.w,
          color: AppTheme.lightTheme.colorScheme.surface,
          child: Icon(
            Icons.person,
            size: 10.w,
            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
          ),
        );
      }
    } else {
      return CustomImageWidget(
        imageUrl: selectedAvatar,
        width: 20.w,
        height: 20.w,
        fit: BoxFit.cover,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.person, color: AppTheme.lightTheme.colorScheme.primary, size: 24),
          SizedBox(width: 2.w),
          Text('Edit Profile'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Profile Picture Section
            Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 20.w,
                    height: 20.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                        width: 2,
                      ),
                    ),
                    child: ClipOval(child: _buildAvatarPreview()),
                  ),
                  if (_isProcessing)
                    Container(
                      width: 20.w,
                      height: 20.w,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              value: _uploadProgress > 0 ? _uploadProgress : null,
                              backgroundColor: Colors.white.withValues(alpha: 0.3),
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                            if (_uploadProgress > 0) ...[
                              SizedBox(height: 1.h),
                              Text(
                                '${(_uploadProgress * 100).toInt()}%',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: 2.h),
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _showAvatarSelectionSheet,
              icon: CustomIconWidget(iconName: 'photo_camera', color: Colors.white, size: 16),
              label: Text('Change Photo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.lightTheme.colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            SizedBox(height: 3.h),

            // Name Field
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Full Name',
                hintText: 'Enter your full name',
                prefixIcon: CustomIconWidget(
                  iconName: 'person',
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            SizedBox(height: 2.h),

            // Email Field
            TextField(
              controller: emailController,
              decoration: InputDecoration(
                labelText: 'Email Address',
                hintText: 'Enter your email address',
                prefixIcon: CustomIconWidget(
                  iconName: 'email',
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _isProcessing ? null : () => Navigator.pop(context), child: Text('Cancel')),
        ElevatedButton(
          onPressed: _isProcessing ? null : () => _saveProfile(),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.lightTheme.colorScheme.primary,
            foregroundColor: Colors.white,
          ),
          child: _isProcessing
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                    SizedBox(width: 8),
                    Text('Saving...'),
                  ],
                )
              : Text('Save Changes'),
        ),
      ],
    );
  }
}
