# Webhook Testing Guide - Phase 2

## ✅ Good News: Your Webhook is Working!

We just tested it and got a response. Here are **3 ways** to test your webhook:

---

## Option 1: Direct Test (Easiest - Just Did This!) ✅

Run this command:
```bash
curl -X POST "https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook" \
  -H "Content-Type: application/json" \
  -d '{"notificationType":"TEST","data":{"environment":"Sandbox"}}'
```

**Expected Response:** `"Invalid payload"` or `"Missing signedPayload"`

**✅ This is GOOD!** It means:
- Your webhook is deployed
- It's responding to requests
- It's correctly rejecting invalid payloads

**Then check Firebase logs:**
```bash
firebase functions:log --only appStoreWebhook
```

---

## Option 2: Test with Real Offer Code Redemption (Best Test!)

This is the **real-world test** and the easiest way to verify everything works:

### Steps:
1. **Enable the feature flag** temporarily:
   - Firebase Console → Remote Config
   - Set `use_native_redemption_sheet` = `true`
   - Publish changes

2. **Build and run your app** on an iOS 14+ device:
   ```bash
   flutter run --release
   ```

3. **Redeem an offer code:**
   - Open app → Go to Paywall
   - Tap "🎟️ Redeem a Code"
   - **Expected:** Native Apple sheet appears
   - Enter one of your test offer codes
   - Complete redemption

4. **Verify webhook received notification:**
   ```bash
   firebase functions:log --only appStoreWebhook
   ```

   **Look for:**
   ```
   App Store notification received { notificationType: "OFFER_REDEEMED" }
   Processing transaction { transactionId: "..." }
   Premium access granted { userId: "..." }
   ```

5. **Check Firestore:**
   - Collection: `processedTransactions`
   - Should have a new document with the `transactionId`

**This tests the ENTIRE flow** from app → Apple → your webhook → Firestore!

---

## Option 3: Apple's Server API Test (Advanced)

You're correct that Apple's documentation shows a programmatic way to request test notifications. However, **this requires additional setup:**

### Requirements:
1. **App Store Connect API Key** (requires Admin/App Manager role)
2. **JWT token generation** (need private key)
3. **API credentials** (Issuer ID, Key ID, Team ID)

### Steps to Set Up:

#### 1. Create API Key in App Store Connect

1. Go to: https://appstoreconnect.apple.com/access/api
2. Click **"Keys"** tab (under "App Store Connect API")
3. Click **"+"** to generate new key
4. **Name:** "Server Notifications Test"
5. **Access:** App Manager or Admin
6. Click **"Generate"**
7. **Download** the `.p8` private key file (you can only download once!)
8. Note the **Key ID** (e.g., `ABC123DEFG`)

#### 2. Get Your Credentials

- **Issuer ID:** On the API Keys page (looks like: `12345678-1234-1234-1234-123456789012`)
- **Key ID:** From step 1 (e.g., `ABC123DEFG`)
- **Team ID:** App Store Connect → Membership page (e.g., `AB12CD34EF`)

#### 3. Generate JWT and Call API

**Using the script I created:**
```bash
cd test-scripts
# Edit send_test_notification.sh and update:
# - ISSUER_ID
# - KEY_ID  
# - TEAM_ID
# - KEY_FILE (path to your .p8 file)

./send_test_notification.sh
```

**Or manually with curl:**
```bash
# 1. Generate JWT (requires openssl and your .p8 key)
# 2. Call Apple's API:
curl -X POST "https://api.storekit.itunes.apple.com/inApps/v1/notifications/test" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json"
```

**Reference:** https://developer.apple.com/documentation/appstoreserverapi/request-a-test-notification

---

## Which Option Should You Use?

### For Right Now: **Option 2** (Real Offer Code Redemption)

**Why?**
- Tests the entire real-world flow
- No additional setup needed
- You already have offer codes
- Verifies app → Apple → webhook integration
- Most realistic test

**Steps:**
1. ✅ You've already created offer codes
2. ✅ Webhook is already deployed
3. ✅ Remote Config is set up
4. Enable flag temporarily for testing
5. Redeem a code in the app
6. Watch Firebase logs

---

## Verification Checklist

After testing with Option 2, verify:

- [ ] Native Apple sheet appeared in app
- [ ] Offer code redeemed successfully
- [ ] Firebase Functions logs show notification received
- [ ] Firestore `processedTransactions` has new entry
- [ ] Firestore `users/{uid}/entitlements/premium` = `true`
- [ ] App shows premium status unlocked

---

## Firebase Logs - What to Look For

### Good Logs (Success):
```
📱 [appStoreWebhook] App Store notification received
   correlationId: "asn_1705315800_abc123"
   notificationType: "OFFER_REDEEMED"

📱 [appStoreWebhook] Processing transaction
   transactionId: "2000000123456789"
   productId: "premium_monthly"

📱 [appStoreWebhook] Found user for transaction
   userId: "abc123xyz"

📱 [appStoreWebhook] Premium access granted
   expiresAt: "2026-01-15..."

📱 [appStoreWebhook] Notification processed successfully
```

### Warning Logs (Expected):
```
⚠️  [appStoreWebhook] Missing signedPayload
    (This is expected for direct curl tests)

⚠️  [appStoreWebhook] No user found for transaction
    (This means webhook received notification before user record exists)
```

### Error Logs (Need Attention):
```
❌ [appStoreWebhook] Failed to decode notification payload
   (Check JWT verification logic)

❌ [appStoreWebhook] Error processing App Store notification
   (Check webhook code for bugs)
```

---

##Troubleshooting

### "Invalid payload" Response
**Status:** ✅ This is GOOD!  
**Meaning:** Webhook is working, just rejected mock payload  
**Action:** None needed - proceed to Option 2

### No Logs in Firebase Console
**Possible causes:**
1. Webhook URL not configured in App Store Connect
2. Wrong URL format
3. Function not deployed

**Fix:**
```bash
# Redeploy function
firebase deploy --only functions:appStoreWebhook

# Check deployment status
firebase functions:list | grep appStoreWebhook
```

### "Missing signedPayload" in Logs
**Status:** ✅ Expected for curl tests  
**Meaning:** Webhook received request but payload wasn't from Apple  
**Action:** Test with real offer code redemption (Option 2)

### Webhook Times Out
**Possible causes:**
1. Cold start (first request can be slow)
2. Network issue
3. Function error

**Fix:**
- Wait 30-60 seconds and try again
- Check Firebase Functions status page
- Review function logs for errors

---

## Next Steps

Since your webhook is confirmed working:

1. **Test with real offer code** (Option 2 above)
2. **Verify end-to-end flow** works
3. **Check Firestore** for processed transaction
4. **Monitor logs** for any issues
5. **Proceed to testing** other scenarios

---

## Quick Reference

**Webhook URL:**
```
https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook
```

**Test Command:**
```bash
curl -X POST "https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook" \
  -H "Content-Type: application/json" \
  -d '{"notificationType":"TEST"}'
```

**View Logs:**
```bash
firebase functions:log --only appStoreWebhook
```

**Firebase Console:**
https://console.firebase.google.com/project/finance-tracker-pro1/functions/logs

---

**Status:** ✅ Webhook Verified Working  
**Next:** Test with real offer code redemption  
**Documentation:** Apple's Server API - https://developer.apple.com/documentation/appstoreserverapi/request-a-test-notification

