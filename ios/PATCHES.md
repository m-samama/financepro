# iOS Patches

This document tracks temporary patches applied to third-party dependencies for Xcode 16 compatibility.

---

## SDWebImage - `typeof` → `__typeof__` Patch

**Status:** Active  
**Added:** 2025-10-11  
**Reason:** Xcode 16 requires `__typeof__` instead of `typeof` in Objective-C code  
**Affects:** SDWebImage 5.x (pulled in by flutter_image_compress and flutter_exif_rotation)

### Problem
SDWebImage uses `typeof(self)` patterns which fail to compile in Xcode 16 with:
```
Call to undeclared function 'typeof'; ISO C99 and later do not support implicit function declarations
```

### Solution
Automated patch script that replaces `typeof(` with `__typeof__(` in all SDWebImage files.

### Files Patched
- `Pods/SDWebImage/SDWebImage/Core/SDWebImageDownloaderOperation.m` (5 occurrences)

### Usage

#### After pod install
```bash
cd ios
ruby scripts/patch_sdwebimage.rb
```

#### Combined workflow (recommended)
```bash
cd ios
./scripts/pod_install_and_patch.sh
```

This wrapper script runs `pod install --repo-update` and then automatically applies the patch.

### Backups
Original files are backed up to `ios/patch_backups/sdwebimage_TIMESTAMP/` before patching.

### Removal
This patch can be removed once:
1. SDWebImage releases an official Xcode 16-compatible version, OR
2. flutter_image_compress/flutter_exif_rotation update to use a compatible version, OR
3. We migrate to alternative image processing libraries

### CI/CD Integration
Add to your iOS build workflow:
```yaml
- name: Install Pods and Apply Patches
  run: cd ios && ./scripts/pod_install_and_patch.sh
```

---

## Notes
- The patch script is idempotent - safe to run multiple times
- Patches are applied to `Pods/` which is typically gitignored
- Team members must run the patch script after `pod install`
- Consider adding a pre-commit hook to remind developers to run the patch

