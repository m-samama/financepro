# Photo Permission Testing Guide

## Overview
This guide will help you test the new photo library permission features that allow users to choose between "None," "Limited Access," and "Full Access" for photo library permissions.

## What Was Fixed

### 1. **iOS Configuration**
- ✅ Added `PHPhotoLibraryPreventAutomaticLimitedAccessAlert` key to `Info.plist`
- This forces iOS to show the full permission dialog with all three options

### 2. **Permission Handling**
- ✅ Added `checkPermissionStatus()` - Check current permission without requesting
- ✅ Added `requestPermissions()` - Explicitly request photo library permissions
- ✅ Improved `ensurePermissions()` - Better handling of permission states
- ✅ Added `openPhotoSettings()` - Direct link to app settings

### 3. **User Interface**
- ✅ Added "Manage Photo Access" option in the photo picker bottom sheet
- ✅ Permission check happens BEFORE showing the image picker
- ✅ Clear dialogs showing current permission status (Full Access, Limited Access, None)
- ✅ Helpful guidance on how to upgrade from Limited to Full Access
- ✅ Direct "Open Settings" button when permissions are denied

## Testing Steps

### Test 1: First-Time Permission Request (Fresh Install)
**Goal**: Verify that users see all three permission options

1. **Delete the app** from your device (or use a test device that never had the app)
2. **Reinstall the app** from Xcode
3. **Navigate to Settings** → Profile section
4. **Tap the profile picture** → Tap "Choose from Gallery"
5. **Expected behavior**:
   - iOS should show a dialog with **three options**:
     - ✅ **None** - No access to photos
     - ✅ **Limited Access** - Select specific photos only
     - ✅ **Full Access** - Access to entire photo library (like Instagram)
   
6. **Try selecting each option**:
   - **Full Access** → Should be able to see all photos in gallery
   - **Limited Access** → Should see photo picker to select specific photos
   - **None** → Should show permission denied dialog with "Open Settings" button

---

### Test 2: Upgrading from Limited to Full Access
**Goal**: Verify users can change from Limited to Full Access

1. **Start with Limited Access** (from Test 1 or Settings)
2. **Tap profile picture** → Tap "Choose from Gallery"
3. **Notice** you can only see the photos you previously selected
4. **Go back** to Settings → Profile
5. **Tap profile picture** → Tap **"Manage Photo Access"**
6. **Expected behavior**:
   - Dialog shows "Limited Access" status
   - Orange warning icon
   - Blue info box explaining how to upgrade
   - "Open Settings" button
7. **Tap "Open Settings"**
   - Should navigate to iOS Settings → ProsperPro → Photos
8. **Change to "Full Access"**
9. **Return to app** and try "Choose from Gallery" again
10. **Expected**: Now you should see your entire photo library

---

### Test 3: Permission Denied Handling
**Goal**: Verify the app handles permission denial gracefully

1. **Go to iOS Settings** → ProsperPro → Photos → **Select "None"**
2. **Open the app** → Settings → Profile → Tap profile picture
3. **Tap "Choose from Gallery"**
4. **Expected behavior**:
   - Permission denied dialog appears
   - Clear message explaining photo access is needed
   - "Open Settings" button
   - "Cancel" button
5. **Tap "Open Settings"**
   - Should navigate to iOS Settings → ProsperPro → Photos
6. **Grant permission** (Limited or Full)
7. **Return to app** and try again
8. **Expected**: Should now work

---

### Test 4: "Manage Photo Access" Feature
**Goal**: Verify the permission status viewer works correctly

1. **For each permission state**, test the "Manage Photo Access" feature:

   **A. With Full Access:**
   - Tap profile picture → "Manage Photo Access"
   - **Expected**: 
     - Green checkmark icon
     - "Full Access" title
     - Message: "You have granted full access..."
     - Only "Close" button (no "Open Settings")

   **B. With Limited Access:**
   - Tap profile picture → "Manage Photo Access"
   - **Expected**:
     - Orange warning icon
     - "Limited Access" title
     - Message explaining limited access
     - Blue info box with instructions
     - "Open Settings" button

   **C. With No Access:**
   - Tap profile picture → "Manage Photo Access"
   - **Expected**:
     - Red block/error icon
     - "No Access" or "Access Denied" title
     - Message explaining access is disabled
     - "Open Settings" button

---

### Test 5: Camera Permission
**Goal**: Verify camera permission works similarly

1. **Tap profile picture** → **"Take Photo"**
2. **Expected**: 
   - First time: Camera permission dialog
   - If granted: Camera opens
   - If denied: Permission denied dialog with "Open Settings"

---

### Test 6: Upload Flow (End-to-End)
**Goal**: Verify the entire upload process works

1. **With Full or Limited Access granted**
2. **Tap profile picture** → "Choose from Gallery"
3. **Select a photo**
4. **Expected behavior**:
   - Progress indicator appears (0% → 100%)
   - Photo is compressed and processed
   - Upload to Firebase Storage
   - Profile picture updates with new image
   - Green success message: "Profile image uploaded successfully!"
5. **Verify**:
   - New photo appears as profile picture
   - Photo persists after app restart
   - Photo is properly sized/compressed

---

## Permission States Comparison

| State | App Behavior | User Experience |
|-------|--------------|-----------------|
| **Full Access** | Can see entire photo library | Best experience - like Instagram |
| **Limited Access** | Can only see selected photos | Must pre-select photos in iOS picker |
| **None/Denied** | Cannot pick photos | Must go to Settings to grant access |

---

## Troubleshooting

### If permission dialog doesn't show all three options:
1. Delete the app completely from device
2. Reinstall from Xcode
3. Make sure you're testing on **iOS 14 or later**
4. Verify `PHPhotoLibraryPreventAutomaticLimitedAccessAlert` is in `Info.plist`

### If "Open Settings" doesn't work:
1. Check that `permission_handler` package is correctly installed
2. Verify iOS version is compatible
3. Try restarting the app

### If photos don't upload:
1. Check internet connection
2. Verify Firebase Storage is properly configured
3. Check console logs for detailed error messages
4. Verify file size is reasonable (compression should reduce to <1MB)

---

## Key Files Modified

1. **`ios/Runner/Info.plist`**
   - Added `PHPhotoLibraryPreventAutomaticLimitedAccessAlert`

2. **`lib/core/services/profile_image_service.dart`**
   - Added `checkPermissionStatus()`
   - Added `requestPermissions()`
   - Improved `ensurePermissions()`
   - Added `openPhotoSettings()`

3. **`lib/presentation/settings/widgets/user_profile_widget.dart`**
   - Added `_checkPermissionsAndPick()` method
   - Added `_showPhotoPermissionInfo()` dialog
   - Added "Manage Photo Access" UI in bottom sheet
   - Updated button tap handlers to check permissions first

---

## Expected Results

After all tests pass, your app should:
- ✅ Show iOS permission dialog with 3 options (None, Limited, Full) - **matching Instagram's behavior**
- ✅ Allow users to choose Full Access for complete photo library access
- ✅ Allow users to choose Limited Access for privacy-conscious photo selection
- ✅ Handle permission denial gracefully with helpful dialogs
- ✅ Provide easy way to upgrade from Limited to Full Access
- ✅ Show clear permission status in "Manage Photo Access"
- ✅ Open iOS Settings directly when user needs to change permissions
- ✅ Successfully upload photos with progress indication

---

## Notes

- The app now matches Instagram's permission UX pattern
- Users have full control over their photo library access level
- Clear feedback at every step of the permission and upload flow
- Robust error handling for all permission states
- Production-ready logging for debugging issues

---

**Last Updated**: October 11, 2025  
**iOS Compatibility**: iOS 14.0 and later  
**Flutter Version**: As per project configuration

