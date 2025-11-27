# 🚀 Deployment Instructions for Premium Fix

The critical fix for Premium Member access has been implemented in the backend code. You **MUST** deploy the updated Firebase Functions for this to work.

## 1. Deploy Firebase Functions

Open your terminal and run:

```bash
cd "/Users/larrycombs/Desktop/Wild Code File/financetracker_pro/functions"
firebase deploy --only functions
```

**Why this is needed:**
- We updated `iapVerify` to accept 'Production' environment receipts from Apple (previously it was strictly checking for 'Sandbox').
- This fixes the issue where valid purchases were being rejected by the backend verification.

## 2. Verify Shared Secret (Critical)

Ensure your Apple Shared Secret is set in the Firebase environment configuration. This is required for validating auto-renewable subscriptions.

Run this command to check if it's set:
```bash
firebase functions:config:get
```

If `apple_shared_secret` or `APPLE_SHARED_SECRET` is missing, set it:

```bash
firebase functions:config:set app.apple_shared_secret="YOUR_SHARED_SECRET_FROM_APP_STORE_CONNECT"
firebase deploy --only functions
```

## 3. Test the Fix

1. Build and run the app on your device.
2. Attempt a purchase or restore.
3. If the first attempt fails, the app will now automatically:
   - Refresh the App Store receipt.
   - Retry verification with the full receipt blob.
   - The backend will now accept both the StoreKit 2 JWS token AND the full receipt blob.

## Summary of Changes

- **Backend (`functions/src/index.ts`):** Updated `verifyApple` to accept `payload.environment === 'Production'` for JWT tokens.
- **Frontend (`PurchaseService.dart`):** Added logging to identify receipt type (JWS vs Blob).

