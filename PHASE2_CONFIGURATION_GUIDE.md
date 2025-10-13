# Phase 2: Configuration & Testing Guide

**Status:** Cloud Function Deployed ✅  
**Webhook URL:** `https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook`

---

## 📋 Configuration Checklist

- [x] Deploy Cloud Function ✅
- [ ] Configure Firebase Remote Config
- [ ] Configure App Store Connect Webhook
- [ ] Create Test Offer Codes
- [ ] Test Native Sheet (iOS 14+)
- [ ] Verify Webhook Processing
- [ ] Test Fallback Scenarios
- [ ] Monitor Metrics

---

## Step 1: Configure Firebase Remote Config ⚙️

### 1.1 Open Firebase Console

1. Go to: https://console.firebase.google.com/project/finance-tracker-pro1
2. Navigate to: **Engage → Remote Config**

### 1.2 Add New Parameter

Click **"Add parameter"** and enter:

**Parameter Details:**
- **Parameter key:** `use_native_redemption_sheet`
- **Description:** "Enable Apple's native offer code redemption sheet (iOS 14+). Controls rollout of native Apple UI for subscription offer codes."
- **Data type:** Boolean
- **Default value:** `false`

### 1.3 Create Conditions (Optional - for Staged Rollout)

#### Option A: Internal Testers Only
**Condition name:** `internal_testers`
- **Applies if:** 
  - User in audience: "Internal Testers" (create this audience first)
  - OR User property `tester_group` equals `beta`
- **Value:** `true`

#### Option B: Percentage Rollout (Canary)
**Condition name:** `ios_10_percent`
- **Applies if:**
  - Platform is iOS
  - Percent of user base: 10%
- **Value:** `true`

#### Option C: Specific App Version
**Condition name:** `version_2_3_and_above`
- **Applies if:**
  - App version >= 2.3.0
  - Platform is iOS
- **Value:** `true`

### 1.4 Publish Changes

1. Click **"Review changes"**
2. Verify parameter is correct
3. Click **"Publish changes"**

### 1.5 Verify in App

The app will fetch this config on startup. To force refresh:
```dart
// In your app initialization
final remoteConfig = FirebaseRemoteConfig.instance;
await remoteConfig.setConfigSettings(RemoteConfigSettings(
  fetchTimeout: const Duration(seconds: 10),
  minimumFetchInterval: Duration.zero, // For testing only!
));
await remoteConfig.fetchAndActivate();
```

**✅ Checkpoint:** Remote Config parameter created and published

---

## Step 2: Configure App Store Connect Webhook 🍎

### 2.1 Log in to App Store Connect

1. Go to: https://appstoreconnect.apple.com
2. Select your app: **ProsperPro / Finance Tracker Pro**

### 2.2 Navigate to App Information

1. Click **"My Apps"**
2. Select your app
3. In the sidebar: **General → App Information**
4. Scroll down to **"App Store Server Notifications"**

### 2.3 Configure Production URL

**Production Server URL:**
```
https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook
```

**Settings:**
- Version: **Version 2** (Important! Not Version 1)
- Enabled: ✅ Yes

### 2.4 Configure Sandbox URL (Same as Production)

**Sandbox Server URL:**
```
https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook
```

**Settings:**
- Version: **Version 2**
- Enabled: ✅ Yes

> **Note:** Our webhook automatically handles both production and sandbox notifications.

### 2.5 Test the Webhook

1. Click **"Send Test Notification"** (in App Store Connect)
2. Select notification type: **"SUBSCRIBED"**
3. Click **"Send"**

### 2.6 Verify in Firebase Console

1. Go to: https://console.firebase.google.com/project/finance-tracker-pro1
2. Navigate to: **Functions → Logs**
3. Filter by function: `appStoreWebhook`
4. Look for log entry:

```json
{
  "message": "App Store notification received",
  "correlationId": "asn_...",
  "notificationType": "SUBSCRIBED",
  "timestamp": "2025-01-..."
}
```

**✅ Checkpoint:** Webhook URL configured and test notification received

---

## Step 3: Create Test Offer Codes 🎟️

### 3.1 Navigate to Subscription Offers

1. In App Store Connect: **My Apps → [Your App]**
2. Sidebar: **Monetization → Subscriptions**
3. Click on your subscription group
4. Click **"Subscription Offers"** tab

### 3.2 Create New Offer

Click **"Create Subscription Offer"** (the blue + button)

**Offer Details:**
- **Reference Name:** "Test - 1 Year Free (Phase 2)"
- **Offer Type:** Promotional Offer
- **Customer Eligibility:**
  - ✅ New Subscribers
  - ✅ Existing Subscribers
  - ✅ Expired Subscribers
- **Applies to introductory offers:** Yes (users can redeem both)

**Pricing:**
- **Duration:** 12 months
- **Offer mode:** Free
- **Number of periods:** 1 (first 12 months free)

**Note:** You can also create shorter test offers (1 month, 3 months) for faster testing.

### 3.3 Save Offer

Click **"Save"** (may take a few minutes to process)

### 3.4 Generate Offer Codes

1. After offer is saved, click on the offer
2. Click **"Create Offer Codes"**
3. **Number of codes:** 50 (for Phase 2 testing)
4. Click **"Generate"**
5. **Download** the CSV file with codes

**CSV Format:**
```csv
Code,Redemption URL
ABC1234DEF,https://apps.apple.com/redeem?ctx=offercodes&id=6752525814&code=ABC1234DEF
XYZ5678GHI,https://apps.apple.com/redeem?ctx=offercodes&id=6752525814&code=XYZ5678GHI
...
```

### 3.5 Save Test Codes Securely

**Important:** These codes are single-use and expire in 6 months!

Save the CSV in a secure location:
```
/Users/larrycombs/Desktop/Wild Code File/financetracker_pro/test-data/phase2-offer-codes.csv
```

**✅ Checkpoint:** Test offer codes created and downloaded

---

## Step 4: Test Native Sheet (iOS 14+) 📱

### 4.1 Prepare Test Device

**Requirements:**
- iOS 14.0 or later (iOS 17+ recommended)
- Physical device preferred (Simulator works but has limitations)
- Signed in to Apple ID with valid payment method
- **Important:** Use a **Sandbox Test Account** for App Store testing

### 4.2 Create Sandbox Test Account (if needed)

1. App Store Connect → **Users and Access → Sandbox Testers**
2. Click **"+"** to add tester
3. Fill in details (use a unique email)
4. Verify email address

### 4.3 Sign in to Sandbox on Device

**On your iOS device:**
1. Settings → App Store
2. **Scroll to bottom** → Sandbox Account
3. Sign in with your sandbox test account
4. **Important:** Do NOT sign out of your real Apple ID, just add sandbox account

### 4.4 Enable Feature Flag for Testing

**Option A: Global Enable (All Users)**
1. Firebase Console → Remote Config
2. Edit `use_native_redemption_sheet`
3. Change default value to `true`
4. Publish changes

**Option B: Enable for Specific Tester**
1. Firebase Console → Remote Config
2. Add condition: User ID equals your test UID
3. Value: `true`
4. Publish changes

### 4.5 Run the App

1. **Build and run** the app on your test device:
   ```bash
   flutter run --release
   # or
   # Open in Xcode and run
   ```

2. **Force quit** the app and restart (to fetch Remote Config)

3. **Navigate** to the Paywall screen

4. **Tap** "🎟️ Redeem a Code"

### 4.6 Expected Behavior

**✅ Success Scenario:**
1. Native Apple sheet appears (white/system UI, not your app's custom dialog)
2. Sheet shows:
   - "Redeem Offer Code" title
   - Text field for code entry
   - "Redeem" button
3. Enter one of your test codes
4. Apple validates and shows subscription details
5. User confirms subscription
6. Sheet dismisses
7. App updates to show premium status

**📱 Screenshots to Take:**
- Native sheet appearance
- Code entry field
- Confirmation dialog
- Premium unlocked screen

### 4.7 Verify Backend Processing

**Immediately after redemption, check:**

1. **Firebase Firestore:**
   - Collection: `processedTransactions`
   - Should contain new document with `transactionId`
   - Check: `notificationType` should be `OFFER_REDEEMED`

2. **User Entitlements:**
   - Collection: `users/{your-test-uid}`
   - Check: `entitlements.premium` should be `true`
   - Check: `entitlements.subscription.active` should be `true`
   - Check: `entitlements.subscription.productId` matches your subscription

3. **Function Logs:**
   - Firebase Console → Functions → Logs
   - Filter: `appStoreWebhook`
   - Look for:
     ```
     App Store notification received { notificationType: "OFFER_REDEEMED" }
     Processing transaction { transactionId: "..." }
     Premium access granted { userId: "..." }
     ```

**✅ Checkpoint:** Native sheet works and backend processes redemption

---

## Step 5: Test Fallback Scenarios 🔄

### Test 5.1: Feature Flag Disabled

1. **Set Remote Config:** `use_native_redemption_sheet` = `false`
2. **Restart app**
3. **Tap** "Redeem a Code"
4. **Expected:** Legacy custom dialog appears (with text field inside app)

### Test 5.2: iOS 13 Simulator

1. **Open iOS 13.7 Simulator** (if available)
2. **Run app**
3. **Tap** "Redeem a Code"
4. **Expected:** 
   - Method channel returns error "Requires iOS 14+"
   - Fallback dialog appears explaining requirement
   - Manual redemption instructions shown

### Test 5.3: Android Device

1. **Run app on Android device**
2. **Tap** "Redeem a Code"
3. **Expected:**
   - Platform unsupported dialog appears
   - Explains offer codes are iOS-only
   - Provides alternative redemption steps

### Test 5.4: Method Channel Timeout

**Simulate by disconnecting device network:**
1. **Enable Airplane Mode** on device
2. **Tap** "Redeem a Code"
3. **Expected:**
   - After 4 seconds, timeout error
   - Fallback dialog with manual instructions

### Test 5.5: Invalid Offer Code

1. **Use native sheet**
2. **Enter invalid code:** `INVALID123`
3. **Expected:**
   - Apple shows error: "This code is not valid"
   - User can try again or cancel

**✅ Checkpoint:** All fallback scenarios work gracefully

---

## Step 6: Verify Webhook & Idempotency 🔐

### Test 6.1: Idempotency (No Duplicate Credits)

**Purpose:** Verify that if Apple sends the same notification twice, we don't grant premium twice.

1. **Redeem an offer code** as normal
2. **Check Firestore:** Note the `transactionId` in `processedTransactions`
3. **Manually trigger** App Store Connect test notification (optional)
4. **Check logs:** Should see "Transaction already processed (idempotent)"
5. **Check Firestore:** `processedTransactions/{transactionId}` should have only one entry
6. **Check user entitlements:** Should not have duplicate premium grants

### Test 6.2: Cross-Device Sync

**Purpose:** Verify that redeeming on Device A updates Device B.

1. **Device A:** Redeem offer code
2. **Wait 10 seconds** (for webhook processing)
3. **Device B:** 
   - Open app (same user account)
   - Should automatically show premium status
   - If not immediate, tap "Restore Purchases"

**Expected:**
- Device B receives premium status within 10 seconds
- Both devices show same expiry date

### Test 6.3: Notification Types

**Test these notification types from App Store Connect:**

1. **SUBSCRIBED:** Send test notification
   - Check logs: Should grant premium
   
2. **DID_RENEW:** Send test notification
   - Check logs: Should extend premium

3. **EXPIRED:** Send test notification
   - Check logs: Should revoke premium

4. **REFUND:** Send test notification
   - Check logs: Should revoke premium + log warning

**✅ Checkpoint:** Webhook processes all notification types correctly

---

## Step 7: Monitor Metrics 📊

### 7.1 Cloud Logging Queries

**Firebase Console → Cloud Logging → Logs Explorer**

#### Query 1: All Webhook Activity
```
resource.type="cloud_function"
resource.labels.function_name="appStoreWebhook"
```

#### Query 2: Successful Redemptions
```
resource.type="cloud_function"
resource.labels.function_name="appStoreWebhook"
jsonPayload.metric="offer_code_redeemed"
```

#### Query 3: Errors
```
resource.type="cloud_function"
resource.labels.function_name="appStoreWebhook"
jsonPayload.metric="appstore_notification_error"
```

#### Query 4: Idempotency Hits
```
resource.type="cloud_function"
resource.labels.function_name="appStoreWebhook"
textPayload=~"already processed"
```

### 7.2 Create Monitoring Dashboard

1. **Cloud Logging → Logs Explorer**
2. **Create metric** from query:
   - Name: `offer_codes_redeemed`
   - Metric type: Counter
   - Filter: `jsonPayload.metric="offer_code_redeemed"`

3. **Create alert:**
   - Alert name: "App Store Webhook Errors"
   - Condition: Error count > 5 in 1 hour
   - Notification: Email

### 7.3 Key Metrics to Track (3-5 Days)

| Metric | Target | Actual |
|--------|--------|--------|
| Native sheet success rate | > 95% | ___ |
| Webhook processing time | < 2s | ___ |
| Idempotency hit rate | 0-5% | ___ |
| Cross-device sync time | < 10s | ___ |
| Fallback trigger rate | < 10% | ___ |
| Fatal errors | 0 | ___ |

**✅ Checkpoint:** Monitoring configured and metrics baseline established

---

## Step 8: Testing Checklist ✅

### Functional Tests

- [ ] Native sheet appears on iOS 14+
- [ ] Offer code redeems successfully
- [ ] Premium status granted in app
- [ ] Firestore `processedTransactions` updated
- [ ] Firestore user `entitlements` updated
- [ ] Cross-device sync works (< 10s)
- [ ] Fallback to custom dialog (flag disabled)
- [ ] iOS < 14 shows fallback
- [ ] Android shows platform unsupported
- [ ] Invalid code shows Apple error

### Backend Tests

- [ ] Webhook receives notifications
- [ ] JWT decoding works
- [ ] Idempotency prevents duplicates
- [ ] All notification types handled:
  - [ ] OFFER_REDEEMED
  - [ ] SUBSCRIBED
  - [ ] DID_RENEW
  - [ ] EXPIRED
  - [ ] REFUND
- [ ] Correlation IDs in logs
- [ ] Metrics logged correctly

### Edge Cases

- [ ] Multiple redemptions (idempotency)
- [ ] Expired offer code
- [ ] User already has premium
- [ ] Network timeout
- [ ] App backgrounded during redemption
- [ ] Quick feature flag toggle

---

## 🐛 Troubleshooting

### Native Sheet Not Appearing

**Symptom:** Legacy dialog shows instead of native sheet

**Checks:**
1. Remote Config value: Is `use_native_redemption_sheet` = `true`?
2. iOS version: Is device >= iOS 14.0?
3. App restart: Did you force quit and reopen?
4. Logs: Check Xcode console for `[AppDelegate]` messages

**Fix:**
- Remote Config: Set value and publish
- Device: Use iOS 14+ device
- Clear app data and restart

### Webhook Not Receiving Notifications

**Symptom:** No logs in Firebase Functions after code redemption

**Checks:**
1. URL configured in App Store Connect?
2. URL matches deployed function?
3. Send test notification from App Store Connect
4. Check function deployment: `firebase functions:log --only appStoreWebhook`

**Fix:**
- Redeploy function: `firebase deploy --only functions:appStoreWebhook`
- Verify URL in App Store Connect
- Check Apple's notification status page

### Premium Not Granted After Redemption

**Symptom:** Code redeemed but premium still locked

**Checks:**
1. Firestore: Is `processedTransactions/{txId}` created?
2. Firestore: Is `users/{uid}/entitlements/premium` = `true`?
3. Function logs: Did webhook process notification?
4. App: Did app call `refreshEntitlements()`?

**Fix:**
- Tap "Restore Purchases" in app
- Check webhook logs for errors
- Verify user UID matches logged UID

### Duplicate Premium Grants (Idempotency Failure)

**Symptom:** User receives premium multiple times

**Checks:**
1. Firestore: Multiple docs in `processedTransactions` with same `transactionId`?
2. Logs: "Transaction already processed" message missing?

**Fix:**
- Check if `transactionId` extraction is correct
- Verify Firestore transaction logic runs atomically
- Review webhook code for race conditions

---

## 📈 Success Criteria for Phase 2

**Before proceeding to Phase 3 (Canary), verify:**

- ✅ Native sheet works on iOS 14+ (5+ successful tests)
- ✅ Backend webhook processes all notifications (0 errors)
- ✅ Idempotency prevents duplicates (tested 2+ times)
- ✅ Cross-device sync < 10 seconds (tested 3+ times)
- ✅ All fallback scenarios work gracefully
- ✅ Monitoring dashboards operational
- ✅ 0 fatal errors in 5 days of testing
- ✅ Internal testers approve UX

**If all criteria met:** ✅ **Ready for Phase 3 (Canary with 10% of users)**

---

## 🚀 Next Steps

**After Phase 2 validation:**

1. **Document findings** in Phase 2 report
2. **Update feature flag** for 10% rollout (Phase 3)
3. **Monitor metrics** daily during canary
4. **Prepare rollback plan** (set flag to false)
5. **Collect user feedback** from testers

---

## 📞 Need Help?

**Quick Reference:**
- Webhook URL: `https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook`
- Feature Flag: `use_native_redemption_sheet`
- Project: `finance-tracker-pro1`

**Useful Commands:**
```bash
# View function logs
firebase functions:log --only appStoreWebhook

# Redeploy function
firebase deploy --only functions:appStoreWebhook

# Check Remote Config
firebase remoteconfig:get

# Build and test app
flutter run --release
```

**Documentation:**
- Setup Guide: `APPLE_OFFER_CODES_SETUP.md`
- Phase 1 Summary: `PHASE1_COMPLETE_SUMMARY.md`
- This Guide: `PHASE2_CONFIGURATION_GUIDE.md`

---

**Phase 2 Status:** 🟡 In Progress  
**Started:** Now  
**Target Completion:** 3-5 days  
**Lead:** You!

Good luck with testing! 🎉

