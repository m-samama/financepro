# Phase 2: URL-Based Redemption Testing

## 🎯 Discovery: URL Redemption is the Correct Method

Your offer codes are configured for **URL-based redemption**, which is a valid Apple promotional offer type.

**Manual Entry:** ❌ "Cannot Redeem Code" error  
**URL Links:** ✅ Works perfectly!

---

## 📱 Test Redemption URLs Now

### Step 1: Pick a Fresh Code

From your CSV, use one you haven't tested yet:

**Test Code 1:**
```
https://apps.apple.com/redeem?ctx=offercodes&id=6752525814&code=R3X4M8PLLHAYEHPF63
```

**Test Code 2:**
```
https://apps.apple.com/redeem?ctx=offercodes&id=6752525814&code=LLL47YT8JFY44RPXFW
```

### Step 2: Open URL in Safari on iPhone

1. **Send URL to your iPhone** (AirDrop, text yourself, email)
2. **Tap the link** in Safari
3. **Apple shows offer details:**
   - Subscription name
   - Offer duration (12 months free)
   - Pricing after offer
4. **Tap "Redeem"**
5. **Authenticate with Face ID/Touch ID**
6. **Apple confirms:** "You're All Set"

### Step 3: Verify App Updates

**In your app:**
1. Should automatically show premium unlocked
2. No need to restart app
3. Premium features immediately available

---

## 🔍 Verify Backend Processing

After successful redemption, check:

### 1. Firebase Functions Logs

```bash
firebase functions:log --only appStoreWebhook --limit 20
```

**Look for:**
```
📱 App Store notification received
   correlationId: "asn_..."
   notificationType: "OFFER_REDEEMED"

📱 Processing transaction
   transactionId: "2000000..."
   productId: "premium_monthly_pr0"

📱 Found user for transaction
   userId: "your-uid"

📱 Premium access granted
   expiresAt: "2026-..."

✅ Notification processed successfully
```

### 2. Firestore Console

**Check Collection: `processedTransactions`**

https://console.firebase.google.com/project/finance-tracker-pro1/firestore/data/processedTransactions

**Expected document:**
```json
{
  "transactionId": "2000000...",
  "productId": "premium_monthly_pr0",
  "notificationType": "OFFER_REDEEMED",
  "processedAt": "2025-01-...",
  "correlationId": "asn_..."
}
```

**Check Collection: `users/{your-uid}`**

Navigate to your user document → `entitlements`:

```json
{
  "premium": true,
  "subscription": {
    "active": true,
    "platform": "ios",
    "productId": "premium_monthly_pr0",
    "originalTransactionId": "2000000...",
    "expiresAt": "2026-01-..."
  },
  "premiumUntil": "2026-01-..."
}
```

---

## ✅ Phase 2 Completion Checklist

After successful URL redemption:

- [x] Native sheet works ✅ (confirmed working)
- [x] Remote Config loads correctly ✅
- [ ] Redemption URL works
- [ ] Apple confirms subscription
- [ ] Webhook receives `OFFER_REDEEMED` notification
- [ ] `processedTransactions` created in Firestore
- [ ] User `entitlements/premium` = `true`
- [ ] App shows premium features
- [ ] Test second code (verify idempotency)

---

## 🎯 Idempotency Test (After First Success)

Once the first redemption works:

### Test: Redeem Same Code Twice

1. **Try the same redemption URL again**
2. **Expected:** Apple says "You've already redeemed this offer"
3. **Check Firestore:** Only ONE `processedTransactions` entry
4. **Check logs:** "Transaction already processed (idempotent)"

**This proves:** No duplicate premium grants ✅

---

## 📊 Success Metrics to Record

After testing 2-3 redemptions, document:

| Metric | Target | Actual |
|--------|--------|--------|
| Redemption success rate | 100% | ___ |
| Time to premium unlock | < 10s | ___ |
| Webhook processing time | < 2s | ___ |
| Idempotency works | Yes | ___ |
| Cross-device sync | < 10s | ___ |

---

## 🚀 Next: Phase 3 Preparation

Once Phase 2 checklist is complete:

### Phase 3 Plan: Canary Rollout (10% of Users)

**Goal:** Test with small percentage of real users

**Duration:** 3-5 days

**Setup:**
1. Keep `use_native_redemption_sheet` = `true` globally
2. Distribute redemption URLs to users (not manual codes)
3. Monitor metrics daily:
   - Redemption success rate
   - Webhook error rate
   - User feedback

**Success Criteria:**
- > 95% redemption success rate
- < 1% error rate
- Positive user feedback
- Zero duplicate premium grants

**If successful → Phase 4: Full rollout to all users**

---

## 📝 User Communication Template

When distributing offer codes to users:

### Email Template:

```
Subject: Your Free Year of ProsperPro Premium!

Hi [Name],

You've been selected for a special offer: Get ProsperPro Premium FREE for 12 months!

To redeem your offer:
1. Tap this link on your iPhone: [REDEMPTION URL]
2. Follow the prompts to confirm your subscription
3. That's it! Enjoy premium features immediately.

Note: This is a one-time offer and expires in 6 months.

Questions? Reply to this email.

- The ProsperPro Team
```

### Important: DO NOT include the raw code

❌ Don't say: "Your code is XP7KY86PLKNAR4MHPH - enter it in the app"  
✅ Do say: "Tap this link to redeem: [URL]"

---

## 🐛 Troubleshooting

### Issue: URL Opens Safari but Doesn't Launch App

**Fix:** Make sure your app is installed before tapping link

### Issue: "Code Already Used"

**Expected behavior** - each code is single-use

### Issue: Webhook Not Receiving Notifications

**Check:**
1. Webhook URL configured in App Store Connect
2. Both Production AND Sandbox URLs set
3. Run: `firebase functions:log --only appStoreWebhook`

### Issue: Premium Not Showing in App

**Check:**
1. User is signed in with same account
2. Firestore `entitlements/premium` = `true`
3. Tap "Restore Purchases" in app

---

## 📞 Support

**Firebase Console:**
- Functions: https://console.firebase.google.com/project/finance-tracker-pro1/functions
- Firestore: https://console.firebase.google.com/project/finance-tracker-pro1/firestore

**Commands:**
```bash
# View webhook logs
firebase functions:log --only appStoreWebhook

# Deploy webhook (if needed)
firebase deploy --only functions:appStoreWebhook
```

---

**Phase 2 Status:** 🟡 Testing in Progress  
**Next Milestone:** Complete redemption test → Phase 3 planning

