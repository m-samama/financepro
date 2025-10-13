# Phase 2: Quick Start Guide 🚀

**Status:** Cloud Function Deployed ✅  
**Your Next Steps:** Manual configuration required

---

## ✅ What's Been Done For You

1. ✅ **Cloud Function Deployed**
   - Function name: `appStoreWebhook`
   - Region: `us-central1`
   - Status: Live and ready

2. ✅ **Webhook URL Ready**
   ```
   https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook
   ```

3. ✅ **Documentation Created**
   - Full configuration guide: `PHASE2_CONFIGURATION_GUIDE.md`
   - This quick start: `PHASE2_QUICK_START.md`

---

## 🎯 Your 3 Required Steps (15 minutes)

### Step 1: Configure Firebase Remote Config (5 min)

1. Open: https://console.firebase.google.com/project/finance-tracker-pro1/config
2. Click **"Add parameter"**
3. Enter:
   - Key: `use_native_redemption_sheet`
   - Type: Boolean
   - Default: `false`
4. Click **"Publish changes"**

**Why:** This feature flag controls whether users see the native Apple sheet or legacy dialog.

---

### Step 2: Configure App Store Connect Webhook (5 min)

1. Open: https://appstoreconnect.apple.com
2. Navigate: **My Apps → [Your App] → General → App Information**
3. Scroll to: **"App Store Server Notifications"**
4. Add **Production URL:**
   ```
   https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook
   ```
5. Set Version: **Version 2** (Important!)
6. Add **Sandbox URL:** (same as production)
7. Click **"Send Test Notification"**

**Why:** Apple will notify this webhook when users redeem offer codes.

---

### Step 3: Create Test Offer Codes (5 min)

1. In App Store Connect: **My Apps → [Your App] → Monetization → Subscriptions**
2. Click **"Subscription Offers"** tab
3. Click **"Create Subscription Offer"**
4. Configure:
   - Name: "Test - 1 Year Free (Phase 2)"
   - Type: Promotional Offer
   - Eligibility: New, Existing, and Expired
   - Duration: 12 months
   - Pricing: Free
5. Click **"Save"**
6. Click **"Create Offer Codes"**
7. Generate: 50 codes
8. **Download CSV**

**Why:** You need actual codes to test the redemption flow.

---

## 🧪 Quick Test (5 minutes)

After completing the 3 steps above:

### 1. Verify Webhook Works
1. In App Store Connect, click **"Send Test Notification"** (from Step 2)
2. Open Firebase Console → Functions → Logs
3. Look for: `"App Store notification received"`

**✅ Success:** You see the log entry  
**❌ Issue:** See troubleshooting section below

### 2. Test Native Sheet (Optional - requires iOS device)
1. Set Remote Config `use_native_redemption_sheet` = `true` (temporarily)
2. Build and run app on iOS 14+ device
3. Navigate to Paywall → Tap "Redeem a Code"
4. **Expected:** Native Apple sheet appears (not custom dialog)

---

## 📊 Verification Checklist

After completing the 3 required steps:

- [ ] Remote Config parameter created and published
- [ ] Webhook URL added to App Store Connect (Production)
- [ ] Webhook URL added to App Store Connect (Sandbox)
- [ ] Test notification sent successfully
- [ ] Function logs show notification received
- [ ] Test offer codes created and downloaded

**All checked?** ✅ Phase 2 configuration complete!

---

## 🐛 Quick Troubleshooting

### "Can't find Remote Config in Firebase Console"
- Navigate: Engage → Remote Config (left sidebar)
- If not visible, enable it in Firebase settings

### "Webhook URL not accepting in App Store Connect"
- Verify URL starts with `https://`
- Ensure no trailing slash
- Copy-paste exactly: `https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook`

### "Test notification not received in logs"
- Wait 30 seconds (can be delayed)
- Check function deployment: `firebase functions:log --only appStoreWebhook`
- Verify URL matches exactly

### "Can't create offer codes"
- Ensure subscription is set up in App Store Connect
- Offer must be saved before generating codes
- Wait 2-3 minutes after saving offer

---

## 📖 Full Documentation

For detailed testing procedures, see:
- **Full Guide:** `PHASE2_CONFIGURATION_GUIDE.md` (comprehensive testing plan)
- **Setup Guide:** `APPLE_OFFER_CODES_SETUP.md` (architecture overview)
- **Phase 1 Summary:** `PHASE1_COMPLETE_SUMMARY.md` (what was built)

---

## 🎯 What Happens Next?

### Current State (After Your 3 Steps)
- ✅ Backend infrastructure ready
- ✅ Webhook listening for Apple notifications
- ✅ Feature flag created (disabled by default)
- ✅ Test codes available

### User Experience Right Now
- All users see **legacy custom dialog** (feature flag = false)
- Zero changes to current user experience
- System ready to test when you enable flag

### Next: Testing Phase (3-5 days)
1. Enable flag for yourself (internal testing)
2. Test native sheet with offer codes
3. Verify webhook processes redemptions
4. Monitor metrics
5. Document any issues

### After Testing: Rollout
- Phase 3: Enable for 10% of users (canary)
- Phase 4: Enable for all users (full rollout)
- Phase 5: Remove legacy code (cleanup)

---

## 🚀 Ready to Continue?

**Completed the 3 required steps?**

**Next action:**
1. Enable feature flag for yourself: Set `use_native_redemption_sheet` = `true`
2. Build app: `flutter run --release`
3. Test native sheet with one of your offer codes
4. Check Firebase logs for webhook processing

**Full testing guide:** See `PHASE2_CONFIGURATION_GUIDE.md` for complete test plan

---

## 📞 Quick Reference

**Webhook URL:**
```
https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook
```

**Feature Flag:**
```
use_native_redemption_sheet
```

**Firebase Project:**
```
finance-tracker-pro1
```

**App Store Connect:**
```
https://appstoreconnect.apple.com
```

**Firebase Console:**
```
https://console.firebase.google.com/project/finance-tracker-pro1
```

---

**Phase 2 Status:** 🟢 Ready for Configuration  
**Time Required:** 15 minutes  
**Difficulty:** Easy (point-and-click configuration)

Let's get this configured! 🎉

