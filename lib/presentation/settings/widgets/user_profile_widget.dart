// user_profile_widget.dart
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';

/// Top-level helper used with compute() to encode bytes to base64 off the UI thread.
String _encodeBytesToBase64(Uint8List bytes) => base64Encode(bytes);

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
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.userData['name'] as String? ?? '');
    emailController = TextEditingController(text: widget.userData['email'] as String? ?? '');
    selectedAvatar = widget.initialAvatar;
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      print('🎯 Starting image picker with source: $source');
      
      // Pick image first (don't show blocking overlay while system picker is open)
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 85,
      );

      if (picked == null) {
        print('⚠️ No image was picked');
        return;
      }

      print('✅ Image picked: ${picked.path}');

      if (!mounted) return;

      // Show processing indicator while converting/reading
      setState(() => _isProcessing = true);

      // Use XFile.readAsBytes() directly instead of File for better cross-platform support
      print('📖 Reading image bytes...');
      final Uint8List bytes = await picked.readAsBytes();
      print('✅ Read ${bytes.length} bytes');

      // Offload heavy base64 conversion
      print('🔄 Converting to base64...');
      final String base64Str = await compute(_encodeBytesToBase64, bytes);
      print('✅ Base64 conversion complete: ${base64Str.length} characters');

      if (!mounted) return;

      final dataUrl = 'data:image/jpeg;base64,$base64Str';
      print('💾 Setting avatar with data URL (${dataUrl.length} chars)');
      
      setState(() {
        selectedAvatar = dataUrl;
        _isProcessing = false;
      });
      
      print('✅ Avatar updated successfully');
    } catch (e, stackTrace) {
      print('❌ Error picking image: $e');
      print('Stack trace: $stackTrace');
      if (mounted) {
        setState(() => _isProcessing = false);
        _showErrorSnackBar('Failed to pick image: ${e.toString()}');
      }
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppTheme.getErrorColor()),
    );
  }

  void _showAvatarSelectionSheet() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 3.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                Container(
                  height: 20.h,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 3.w,
                      mainAxisSpacing: 2.h,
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
                ),
              ],
            ),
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
                        color: Colors.black.withValues(alpha: 0.35),
                        shape: BoxShape.circle,
                      ),
                      child: Center(child: CircularProgressIndicator()),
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
        TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
        ElevatedButton(
          onPressed: _isProcessing
              ? null
              : () {
                  print('💾 Save Changes button pressed');
                  print('📸 Selected avatar: ${selectedAvatar.substring(0, 50)}...');
                  
                  // Update the profile data
                  final updatedUserData = Map<String, dynamic>.from(widget.userData);
                  updatedUserData['name'] = nameController.text.trim();
                  updatedUserData['email'] = emailController.text.trim();
                  updatedUserData['avatar'] = selectedAvatar;

                  print('📤 Calling onProfileUpdated callback');
                  // Call the callback to update parent widget
                  widget.onProfileUpdated?.call(updatedUserData);

                  print('✅ Closing dialog');
                  Navigator.pop(context);
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.lightTheme.colorScheme.primary,
            foregroundColor: Colors.white,
          ),
          child: Text('Save Changes'),
        ),
      ],
    );
  }
}
