# Remote Config Fix - Native Redemption Sheet

## 🎯 Issue Found & Fixed

### Problem:
The "Redeem a Code" button was showing the **legacy custom dialog** instead of the **native Apple sheet** even though the feature flag was set to `true`.

### Root Cause:
**Firebase Remote Config was never initialized** in the app! The feature flag check was always returning the default value (`false`) because the config hadn't been fetched from Firebase.

---

## ✅ What Was Fixed

### Changes Made to `lib/main.dart`:

1. **Added Import:**
   ```dart
   import 'package:firebase_remote_config/firebase_remote_config.dart';
   ```

2. **Added Initialization** (after Firebase init):
   ```dart
   // Initialize Remote Config for feature flags
   final remoteConfig = FirebaseRemoteConfig.instance;
   await remoteConfig.setConfigSettings(RemoteConfigSettings(
     fetchTimeout: const Duration(seconds: 10),
     minimumFetchInterval: const Duration(hours: 1),
   ));
   
   // Set defaults
   await remoteConfig.setDefaults(const {
     'use_native_redemption_sheet': false,
   });
   
   // Fetch and activate
   await remoteConfig.fetchAndActivate();
   ```

3. **Added Debug Logging:**
   ```dart
   debugPrint('🎟️ use_native_redemption_sheet = ${remoteConfig.getBool('use_native_redemption_sheet')}');
   ```

---

## 📱 What to Look For When App Launches

### 1. Check Console Logs

When the app starts, you should see these logs in Xcode console:

```
✅ Firebase initialized successfully
✅ Remote Config initialized and fetched
🎟️ use_native_redemption_sheet = true  ← Should be TRUE!
```

**If you see `false`:**
- Double-check Firebase Console → Remote Config
- Verify you clicked "Publish changes"
- Wait 30 seconds and restart the app

### 2. Test the Redemption Flow

1. **Navigate to Paywall screen**
2. **Tap "🎟️ Redeem a Code"**
3. **Expected behavior:**

   **✅ Native Apple Sheet (Correct):**
   - White/system UI modal appears
   - Shows "Redeem Offer Code" title
   - Has a clean text field
   - Shows your app icon or subscription image
   - Has "Redeem" and "Cancel" buttons
   - **This is Apple's UI, not your app's custom dialog**

   **❌ Custom Dialog (Wrong - means flag still false):**
   - Dialog uses your app's theme colors
   - Shows "Enter Promo Code" title
   - Has "Apply Code" button
   - **This means Remote Config isn't fetching properly**

### 3. Enter Offer Code

Once the native sheet appears:
1. **Enter one of your test offer codes** (from App Store Connect)
2. **Tap "Redeem"**
3. **Apple validates the code**
4. **Subscription details shown**
5. **Confirm subscription**
6. **Sheet dismisses**

### 4. Verify Backend Processing

After redemption, check:

**Firebase Console → Functions → Logs:**
```
App Store notification received { notificationType: "OFFER_REDEEMED" }
Processing transaction { transactionId: "..." }
Found user for transaction { userId: "..." }
Premium access granted { userId: "..." }
Notification processed successfully
```

**Firebase Console → Firestore:**
- Collection: `processedTransactions/{transactionId}`
- Collection: `users/{your-uid}/entitlements/premium` = `true`

---

## 🐛 Troubleshooting

### Still Seeing Legacy Custom Dialog?

**Possible causes:**

1. **Remote Config not published:**
   - Go to Firebase Console → Remote Config
   - Verify `use_native_redemption_sheet` = `true`
   - Click "Publish changes" if you see pending changes

2. **App using cached config:**
   - Force quit the app completely
   - Restart the app (this triggers a fresh fetch)

3. **Network issue during fetch:**
   - Check console logs for "Remote Config init failed"
   - Ensure device has internet connection
   - Try again in a minute

4. **iOS version < 14:**
   - Native sheet requires iOS 14+
   - Check device iOS version:
