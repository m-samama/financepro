# Phase 3: Canary Rollout Guide

**Status:** Ready to Start  
**Duration:** 3-5 Days  
**Goal:** Test with small group of real users before full rollout

---

## 🎯 Phase 3 Overview

**What is a Canary Rollout?**
A controlled test with a small percentage of real users to validate the system works in production before rolling out to everyone.

**Your Canary Plan:**
- **Group Size:** 5-10 beta testers
- **Duration:** 3-5 days
- **Monitoring:** Daily check of metrics
- **Decision Point:** Go/No-Go for Phase 4 full rollout

---

## 📋 Phase 3 Checklist

### Pre-Launch (Day 0) - Today

- [ ] **Select 5-10 beta testers**
  - Ideal: Mix of iOS versions (14+)
  - Include both new and existing users
  - Responsive users who can provide feedback

- [ ] **Prepare redemption URLs**
  - Pick 5-10 codes from your CSV
  - Create unique URLs for each tester
  - Track which user gets which code

- [ ] **Create email template**
  - Clear instructions
  - Redemption URL (clickable link)
  - What to expect
  - How to provide feedback

- [ ] **Set up monitoring dashboard**
  - Firebase Console bookmarked
  - Webhook logs ready
  - Firestore collections ready to check

### Launch Day (Day 1)

- [ ] **Send emails to beta testers**
  - Personalized with their redemption URL
  - Clear call-to-action
  - Timeline for feedback

- [ ] **Monitor initial redemptions**
  - Check webhook logs every 2-4 hours
  - Verify Firestore updates
  - Note any errors immediately

- [ ] **Document initial metrics**
  - How many redeemed in first 24 hours?
  - Any errors?
  - Any user questions/issues?

### Monitoring Period (Days 2-4)

- [ ] **Daily check-in**
  - Review webhook logs once per day
  - Check for any errors
  - Note redemption count

- [ ] **Collect user feedback**
  - Did redemption work smoothly?
  - Premium features working?
  - Any confusion or issues?

- [ ] **Track metrics** (see table below)

### Evaluation (Day 5)

- [ ] **Review all metrics**
  - Calculate success rate
  - Review error logs
  - Summarize user feedback

- [ ] **Make Go/No-Go decision**
  - If >95% success → Proceed to Phase 4
  - If <95% success → Fix issues, extend Phase 3

---

## 📧 Email Templates

### Template 1: Beta Tester Invitation

```
Subject: You're Invited: 1 Year FREE Premium Access to ProsperPro

Hi [First Name],

Great news! You've been selected as a beta tester for ProsperPro Premium.

🎁 YOUR EXCLUSIVE OFFER: 12 Months of Premium - FREE

Tap this link to redeem your offer:
[REDEMPTION URL]

What You'll Get:
✓ Access to Achievements & Rewards
✓ Advanced financial analytics
✓ ProsperPal AI assistant (coming soon)
✓ All premium features for 12 months

Important Details:
• This offer is exclusive to you
• No credit card required upfront
• After 12 months: $5.99/month (cancel anytime before)
• Must redeem by [DATE - 6 months from now]

How to Redeem:
1. Tap the link above on your iPhone
2. Review the offer details
3. Tap "Redeem" to activate
4. Enjoy premium features immediately!

We'd Love Your Feedback:
After redeeming, please reply to this email with:
- Was the redemption process smooth?
- Are the premium features working well?
- Any issues or suggestions?

Questions? Just reply to this email.

Thanks for being a valued ProsperPro user!

- The ProsperPro Team

---
[Redemption Link: REDEMPTION_URL_HERE]
```

### Template 2: Follow-Up (Day 3)

```
Subject: Quick Check-In: Your ProsperPro Premium Access

Hi [First Name],

Just checking in! We noticed you haven't redeemed your free year of ProsperPro Premium yet.

Your exclusive link is still active:
[REDEMPTION URL]

Remember:
✓ 12 months completely FREE
✓ No credit card needed
✓ Takes less than 30 seconds
✓ Cancel anytime before charges start

Tap the link above to claim your premium access.

Need help? Just reply to this email.

Best,
The ProsperPro Team
```

### Template 3: Thank You + Feedback Request (Day 4)

```
Subject: Thank You! Quick Feedback on Your Premium Experience?

Hi [First Name],

Thanks for redeeming your ProsperPro Premium access!

We'd love to hear about your experience:

1. Was the redemption process easy? (Yes/No)
2. Are the premium features working well? (Yes/No/Some Issues)
3. Any feedback or suggestions?

Just hit reply and let us know!

Your feedback helps us improve ProsperPro for everyone.

Enjoying Premium? Share the love:
[App Store Review Link]

Thanks again!
- The ProsperPro Team
```

---

## 📊 Metrics to Track

### Primary Metrics (Critical)

| Metric | Target | How to Check |
|--------|--------|--------------|
| **Redemption Success Rate** | >95% | (Successful / Total Sent) × 100 |
| **Webhook Processing Success** | 100% | Check logs for errors |
| **Premium Activation Rate** | 100% | Check Firestore `entitlements/premium` |
| **Error Rate** | <1% | Count errors in webhook logs |

### Secondary Metrics (Nice to Have)

| Metric | Target | How to Check |
|--------|--------|--------------|
| **Time to Redeem** | <2 minutes | User feedback |
| **User Satisfaction** | >4/5 | Feedback responses |
| **Feature Usage** | >80% using 1+ premium feature | Analytics |
| **Support Requests** | <2 | Email count |

---

## 🔍 Daily Monitoring Checklist

### Every Day During Phase 3:

**1. Check Webhook Logs (5 minutes)**
```bash
firebase functions:log --only appStoreWebhook --limit 50
```

**Look for:**
- ✅ "App Store notification received"
- ✅ "OFFER_REDEEMED" notifications
- ✅ "Premium access granted"
- ❌ Any error messages

**2. Check Firestore (3 minutes)**

**Collection: `processedTransactions`**
- Count: Should match number of redemptions
- Check: All have `notificationType: "OFFER_REDEEMED"`

**Collection: `users`**
- Spot-check 2-3 beta testers
- Verify: `entitlements.premium = true`

**3. Review User Feedback (5 minutes)**
- Check email replies
- Note any issues or questions
- Document in spreadsheet

**4. Update Tracking Spreadsheet**

| User | Email Sent | Redeemed | Premium Active | Feedback | Issues |
|------|------------|----------|----------------|----------|--------|
| User1 | ✅ Day 1 | ✅ Day 1 | ✅ | "Easy!" | None |
| User2 | ✅ Day 1 | ✅ Day 2 | ✅ | - | None |
| User3 | ✅ Day 1 | ❌ | ❌ | - | No response |

---

## 🚨 Issue Response Plan

### If User Reports Redemption Failed:

**Response:**
```
Hi [Name],

Sorry to hear that! Let's get this fixed.

Can you tell me:
1. What error message did you see?
2. Are you using iOS 14 or later?
3. Did you tap the link or try to enter the code manually?

In the meantime, try this:
1. Make sure you're on WiFi or cellular data
2. Tap the redemption link again (don't enter code manually)
3. If prompted, sign in to your Apple ID

If still not working, I'll send you a fresh link.

Thanks,
[Your Name]
```

**Investigation:**
1. Check webhook logs for their transaction
2. Check Firestore for their user document
3. Verify code hasn't been used already
4. Send fresh code if needed

### If Webhook Errors Appear:

**Action:**
1. **Identify the error type:**
   - Permission denied → Check Firestore rules
   - Object not found → Check storage path
   - Timeout → Check function performance

2. **Check if it's affecting users:**
   - Is premium still granted despite error?
   - Are users experiencing issues?

3. **Fix if critical:**
   - Redeploy function if needed
   - Update Firestore rules if needed
   - Monitor closely

4. **Document for review:**
   - Add to issues list
   - Decide if Phase 3 should continue or pause

---

## ✅ Phase 3 Success Criteria

**Proceed to Phase 4 if ALL of these are met:**

- ✅ **Redemption success rate >95%**
  - At least 9 out of 10 beta testers redeemed successfully

- ✅ **Zero critical errors**
  - No errors that prevented premium activation
  - Minor logging errors acceptable

- ✅ **Positive user feedback**
  - Average satisfaction >4/5
  - No major UX complaints

- ✅ **Webhook processing 100% successful**
  - All redemptions logged in Firestore
  - All entitlements updated correctly

- ✅ **No duplicate provisioning**
  - Each user only granted premium once
  - Idempotency working correctly

- ✅ **Cross-device sync working**
  - Users with multiple devices see premium on all

**If ANY criteria not met:**
- Investigate root cause
- Fix the issue
- Extend Phase 3 with new testers
- Re-evaluate after fixes

---

## 📈 Phase 3 Report Template

**At End of Phase 3, Document:**

### Metrics Summary
```
Phase 3 Canary Rollout Report
Period: [Start Date] to [End Date]

Participants: 10 beta testers
Redemptions: 9/10 (90%)
Success Rate: 100% (of those who redeemed)
Webhook Errors: 0
Average Satisfaction: 4.5/5

Issues Encountered:
1. [Issue 1 and resolution]
2. [Issue 2 and resolution]

User Feedback Highlights:
- "Super easy to redeem!"
- "Love the premium features"
- [Any negative feedback]

Recommendation: ✅ Proceed to Phase 4 Full Rollout
```

---

## 🚀 Next Steps After Phase 3

### If Phase 3 Successful:

**Phase 4: Full Rollout**
1. Keep `use_native_redemption_sheet = true` (already enabled)
2. Distribute remaining codes to all users
3. Continue monitoring (less frequent)
4. Scale up support resources

### If Phase 3 Has Issues:

**Iteration Plan:**
1. Document all issues
2. Implement fixes
3. Extend Phase 3 with fresh testers
4. Re-evaluate after 3-5 more days

---

## 📞 Support During Phase 3

**Availability:**
- Check emails 2-3 times daily
- Respond within 4 hours during business hours
- Be ready to fix critical issues quickly

**Escalation:**
- Critical errors → Fix immediately
- User can't redeem → Send new code within 24 hours
- Webhook issues → Redeploy function same day

---

## 🎯 Quick Start: Phase 3 Launch Today

**Right now, you can:**

### 1. Select Your Beta Testers (10 minutes)
Pick 5-10 users who:
- Are active in your app
- Have iOS 14+ (check if possible)
- Respond to emails
- Mix of new and existing users

### 2. Assign Redemption URLs (5 minutes)
From your CSV:
- Row 1: User 1 - [Name]
- Row 2: User 2 - [Name]
- Row 3: User 3 - [Name]
- etc.

### 3. Send Emails (15 minutes)
- Customize the template above
- Send to all 5-10 testers
- BCC yourself for tracking

### 4. Set Up Monitoring (5 minutes)
- Bookmark: https://console.firebase.google.com/project/finance-tracker-pro1/functions/logs
- Bookmark: https://console.firebase.google.com/project/finance-tracker-pro1/firestore
- Create tracking spreadsheet

### 5. Wait and Monitor (3-5 days)
- Check logs once per day
- Respond to user emails promptly
- Track metrics in spreadsheet

---

**Phase 3 Duration:** 3-5 days  
**Expected Outcome:** Validation that system works at scale  
**Next:** Phase 4 Full Rollout or Phase 3 Extension (based on results)

**Ready to start Phase 3? Begin with selecting your beta testers!** 🚀

