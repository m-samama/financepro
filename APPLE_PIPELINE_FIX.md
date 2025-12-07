# Apple IAP Pipeline & Firebase Fixes

## 🔍 Analysis of the Issue

We have analyzed the Firebase Cloud Functions (`functions/src/index.ts`) and the Apple communication pipeline.

**Key Findings:**
1. **Product ID Mismatch**: The backend was expecting an exact match for product IDs (e.g., `premium_monthly` vs `premium_monthly_pro`). We confirmed that the "Flexible Product ID Matching" logic is implemented.
2. **Apple Shared Secret**: Auto-renewable subscriptions **REQUIRE** an Apple Shared Secret to be verified via the `verifyReceipt` API. If this is missing from your Firebase config, verification will fail with "verification failed" (Apple status 21004).
3. **Error Visibility**: The previous code swallowed specific errors from Apple, returning a generic "verification failed".

## ✅ Fixes Implemented

We have updated `functions/src/index.ts` with the following improvements:

### 1. Critical Shared Secret Check
The `verifyApple` function now explicitly checks for `APPLE_SHARED_SECRET`. If it's missing during a subscription verification, it logs a **CRITICAL** error and returns a specific `missing_shared_secret` error code.

### 2. Enhanced Error Reporting
The `iapVerify` function now returns specific error messages to the app:
- `product_id_mismatch`: If the purchased product doesn't match any valid subscription ID.
- `missing_shared_secret`: If the backend configuration is incomplete.
- `apple_status_21004`: If the shared secret is invalid.
- `apple_status_21007`: If a sandbox receipt was sent to production (and retry failed).

### 3. Active Trigger Verification
We verified the "active trigger" pipeline:
- **Initial Purchase**: The app calls `iapVerify`, which verifies with Apple and **writes to Firestore** (`users/{uid}`).
- **App Listener**: `EntitlementsService` in the app listens to `users/{uid}` and updates the UI immediately.
- **Renewals**: The `appStoreWebhook` function handles `DID_RENEW` events and updates the same Firestore document, ensuring continuity.

## 🚀 Action Required: Set Apple Shared Secret

You **MUST** ensure the Apple Shared Secret is set in your Firebase environment configuration for these fixes to work.

1.  **Get the Shared Secret** from App Store Connect:
    *   Go to **App Store Connect** > **Users and Access** > **Shared Secret**.
    *   Generate or copy the secret (e.g., `a1b2c3d4...`).

2.  **Set it in Firebase**:
    Run this command in your terminal:
    ```bash
    cd functions
    firebase functions:config:set app.apple_shared_secret="YOUR_SECRET_HERE"
    # OR if you use process.env directly in your deployment script:
    # Ensure APPLE_SHARED_SECRET is in your .env file
    ```

3.  **Deploy the Functions**:
    ```bash
    firebase deploy --only functions:iapVerify,functions:appStoreWebhook
    ```

## 🧪 How to Test

1.  **Open the App** and attempt a purchase (Sandbox).
2.  **Monitor Logs**:
    ```bash
    firebase functions:log --only iapVerify
    ```
3.  **Look for specific errors**:
    *   If you see `missing_shared_secret`, set the config as above.
    *   If you see `apple_status_21004`, your shared secret is incorrect.
    *   If you see `verified: true`, the fix is working!

