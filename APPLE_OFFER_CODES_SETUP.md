# Apple Native Offer Codes - Phase 1 Setup Guide

## Overview
This guide documents the Phase 1 setup for migrating from custom promo codes to Apple's native offer code system. All changes are behind a feature flag with no user impact.

---

## 📋 What Was Implemented

### ✅ iOS Native Integration
- **File:** `ios/Runner/AppDelegate.swift`
- **Changes:** Added method channel for `presentCodeRedemptionSheet()`
- **Method:** `com.financetracker.prosperpro/iap`
- **Requires:** iOS 14+ (gracefully falls back on older versions)

### ✅ Flutter Service Layer
- **File:** `lib/core/services/apple_offer_code_service.dart`
- **Features:**
  - Native iOS redemption sheet presentation
  - Feature flag integration
  - Timeout handling (4 seconds)
  - Comprehensive fallback dialogs
  - Platform detection (iOS-only support)

### ✅ Legacy Code Deprecation
- **File:** `lib/core/services/purchase_service.dart`
- **Changes:**
  - Marked `showPromoCodeDialog()` as `@Deprecated`
  - Marked `_processPromoCode()` as `@Deprecated`
  - Marked `_validatePromoCodeWithBackend()` as `@Deprecated`
  - Updated `showNativeCodeRedemptionSheet()` to use new service with feature flag
- **Status:** Legacy methods remain functional during migration period

### ✅ Backend Webhook
- **File:** `functions/src/index.ts`
- **Function:** `appStoreWebhook`
- **Features:**
  - Handles App Store Server Notifications (v2)
  - Idempotent processing via `processedTransactions` collection
  - Comprehensive logging and metrics
  - Supports notification types:
    - `SUBSCRIBED` - New subscription
    - `DID_RENEW` - Renewal
    - `EXPIRED` - Subscription expired
    - `REFUND` - Refund issued
    - `OFFER_REDEEMED` - **Offer code redeemed**
  - **Security Note:** JWT signature verification TODO (marked in code)

---

## 🔧 Firebase Remote Config Setup

### Feature Flag Configuration

1. **Open Firebase Console**
   - Navigate to: **Engage → Remote Config**

2. **Add Parameter**
   - **Key:** `use_native_redemption_sheet`
   - **Type:** Boolean
   - **Default Value:** `false` (native sheet disabled by default)
   - **Description:** "Enable Apple's native offer code redemption sheet (iOS 14+)"

3. **Optional: Create Conditions**
   - **Condition Name:** `iOS Beta Testers`
   - **Applies if:** App version >= 2.3.0 AND Platform = iOS
   - **Value:** `true`

4. **Publish Changes**
   - Click "Publish Changes" in Remote Config console

### Flutter Code Integration
The app automatically fetches this flag on startup (no additional code needed).

---

## 🔐 App Store Server Notifications Setup

### 1. Deploy Cloud Function
```bash
cd functions
npm run build
firebase deploy --only functions:appStoreWebhook
```

### 2. Get Webhook URL
After deployment, note the URL:
```
https://us-central1-<your-project-id>.cloudfunctions.net/appStoreWebhook
```

### 3. Configure in App Store Connect

1. **Log in to App Store Connect**
   - Navigate to: **Apps → [Your App] → General → App Information**

2. **Scroll to "App Store Server Notifications"**

3. **Add Production Server URL**
   - URL: `https://us-central1-<your-project-id>.cloudfunctions.net/appStoreWebhook`
   - Version: **Version 2**

4. **Add Sandbox Server URL** (for testing)
   - Same URL as production (function handles both)

5. **Test the Endpoint**
   - Click "Send Test Notification"
   - Check Firebase Console → Functions → Logs for confirmation

### 4. Verify Firestore Structure

The webhook creates these collections:

#### `processedTransactions/{transactionId}`
```json
{
  "transactionId": "2000000123456789",
  "productId": "premium_monthly",
  "notificationType": "OFFER_REDEEMED",
  "subtype": null,
  "processedAt": "2025-01-15T10:30:00Z",
  "correlationId": "asn_1705315800_abc123",
  "rawPayload": { /* decoded notification */ }
}
```

#### `users/{userId}/entitlements`
```json
{
  "premium": true,
  "subscription": {
    "active": true,
    "platform": "ios",
    "productId": "premium_monthly",
    "originalTransactionId": "2000000123456789",
    "expiresAt": "2026-01-15T10:30:00Z",
    "lastVerified": "2025-01-15T10:30:00Z"
  },
  "premiumUntil": "2026-01-15T10:30:00Z"
}
```

---

## 🧪 Testing Phase 1 (Sandbox)

### 1. Enable Feature Flag for Testing
In Firebase Remote Config:
- Set `use_native_redemption_sheet` = `true` for your test account
- Or set it globally to `true` temporarily

### 2. Create Test Offer Codes in App Store Connect

1. **Navigate to:** Apps → [Your App] → Subscriptions → Subscription Offers
2. **Create New Offer:**
   - **Name:** "Test 1 Month Free"
   - **Offer Type:** Free for first period
   - **Duration:** 1 month
   - **Eligibility:** New, Existing, and Expired Subscribers
3. **Generate Codes:**
   - Click "Create Codes"
   - Generate 10-50 codes
   - Download codes CSV

### 3. Test Flow (iOS Device or Simulator with iOS 14+)

1. **Open the app**
2. **Navigate to Paywall Screen**
3. **Tap "🎟️ Redeem a Code"**
4. **Expected Behavior:**
   - If feature flag is `true` AND iOS 14+: **Apple native sheet appears**
   - If feature flag is `false` OR iOS < 14: **Legacy custom dialog appears**
   - If Android: **Platform unsupported dialog appears**

5. **Enter a test offer code**
6. **Complete redemption in Apple sheet**
7. **Verify:**
   - App Store shows "Subscribed"
   - Firebase Console → Firestore → `processedTransactions` has new entry
   - Firebase Console → Firestore → `users/{uid}/entitlements/premium` = `true`
   - Firebase Console → Functions → Logs show webhook processing

### 4. Check Logs

**Firebase Console → Functions → Logs:**
```
App Store notification received { notificationType: "OFFER_REDEEMED", correlationId: "..." }
Processing transaction { transactionId: "...", productId: "premium_monthly" }
Found user for transaction { userId: "...", transactionId: "..." }
Premium access granted { userId: "...", expiresAt: "..." }
Notification processed successfully { transactionId: "..." }
```

---

## 📊 Monitoring Metrics

The webhook logs these metrics (viewable in Cloud Logging):

- `appstore_notification_processed` - Successful processing
- `appstore_notification_error` - Processing failures
- `appstore_orphan_notification` - Notifications with no matching user
- `offer_code_redeemed` - Offer code redemptions
- `premium_granted_appstore` - Premium access granted
- `subscription_expired` - Subscriptions expired
- `premium_refunded` - Refunds processed

### Create Alerts (Optional)

**Firebase Console → Cloud Logging → Logs Explorer:**
```
resource.type="cloud_function"
resource.labels.function_name="appStoreWebhook"
jsonPayload.metric="appstore_notification_error"
```

Create alert for this query with threshold > 5 errors in 1 hour.

---

## 🚀 Rollout Strategy

### Current Status: **Phase 1 Complete ✅**
- Feature flag: `false` (disabled)
- Legacy system: Active
- Native sheet: Available but not shown to users
- Webhook: Deployed and listening

### Next Steps (Phase 2 - Staging Tests)
1. Create offer codes in App Store Connect sandbox
2. Enable feature flag for internal testers (5-10 users)
3. Test end-to-end flow
4. Monitor metrics for 3-5 days
5. Fix any issues before Phase 3

### Phase 3 - Canary (5-10% of users)
1. Set Remote Config condition: 10% of iOS users
2. Monitor metrics daily
3. Compare conversion rates vs. legacy

### Phase 4 - Full Rollout
1. Set feature flag = `true` for all iOS 14+ users
2. Keep legacy as fallback for iOS < 14 and Android

### Phase 5 - Cleanup (60-90 days later)
1. Remove deprecated methods
2. Archive legacy promo data
3. Update docs

---

## 🔒 Security Improvements Needed (Production)

### ⚠️ CRITICAL: JWT Signature Verification

The current webhook decodes JWTs but **does not verify Apple's signature**.

**Before production:**
1. Install JWT verification library:
   ```bash
   npm install jsonwebtoken jwks-rsa
   ```

2. Implement signature verification:
   ```typescript
   import jwt from 'jsonwebtoken';
   import jwksClient from 'jwks-rsa';
   
   const client = jwksClient({
     jwksUri: 'https://api.storekit.itunes.apple.com/v1/jwks'
   });
   
   function getKey(header, callback) {
     client.getSigningKey(header.kid, (err, key) => {
       const signingKey = key.publicKey || key.rsaPublicKey;
       callback(null, signingKey);
     });
   }
   
   function verifyAppleJWT(token: string): Promise<any> {
     return new Promise((resolve, reject) => {
       jwt.verify(token, getKey, { algorithms: ['ES256'] }, (err, decoded) => {
         if (err) reject(err);
         else resolve(decoded);
       });
     });
   }
   ```

3. Replace `decodeJWT(signedPayload)` with `await verifyAppleJWT(signedPayload)`

### Additional Security
- Rate limit webhook endpoint (add Firebase App Check)
- Store App Store shared secret in Secret Manager
- Add IP allowlist for Apple's notification servers (if available)

---

## 📝 Migration Notes

### What's Preserved
- All legacy promo codes (`MOMENTUM2025`, `LIMITLESS2025`, `GOLDENYEAR`) continue to work
- Custom dialog still functional for unsupported platforms
- Backend validation function remains operational

### What's Changed
- New code path for iOS 14+ with feature flag
- iOS method channel added (no breaking changes)
- New webhook endpoint (non-breaking addition)

### Rollback Plan
If issues arise:
1. Set Remote Config `use_native_redemption_sheet` = `false`
2. All users immediately fall back to legacy custom dialog
3. No code deployment needed (instant rollback)

---

## 🐛 Troubleshooting

### Native Sheet Doesn't Appear
1. Check feature flag value in Remote Config
2. Verify iOS version >= 14.0
3. Check Xcode console for `[AppDelegate]` logs
4. Ensure method channel name matches: `com.financetracker.prosperpro/iap`

### Webhook Not Receiving Notifications
1. Verify URL in App Store Connect matches deployed function URL
2. Check Cloud Function logs for incoming requests
3. Send test notification from App Store Connect
4. Ensure function is deployed: `firebase deploy --only functions:appStoreWebhook`

### Idempotency Issues
1. Check `processedTransactions` collection for duplicate entries
2. Verify `transactionId` is being extracted correctly
3. Review logs for "Transaction already processed" messages

### Legacy Code Still Used After Enabling Flag
1. Force quit and restart app (Remote Config fetches on startup)
2. Verify Remote Config parameter name: `use_native_redemption_sheet`
3. Check app logs for feature flag value

---

## 📞 Support

For issues or questions during Phase 1:
- Check Firebase Console → Functions → Logs
- Review Firestore `processedTransactions` for processing history
- Monitor Remote Config for feature flag distribution

**Phase 1 Status:** ✅ Complete - Ready for Phase 2 (Staging Tests)

