# Premium Upgrade Fix - Deployment Checklist

## Overview
This checklist guides you through deploying the premium upgrade fix that resolves the critical issue where iOS users upgrading to Premium weren't having their status updated in Firebase.

**CRITICAL BUGS FIXED**:
1. ✅ `originalTransactionId` not being saved during initial purchase
2. ✅ Webhook queries failing to find users due to missing fields
3. ✅ No fallback queries for user lookup in webhooks
4. ✅ Missing idempotency checks causing potential duplicate processing
5. ✅ Insufficient error logging and metrics

---

## Pre-Deployment Checklist

### 1. Review Changes
- [ ] Review `functions/src/index.ts` changes
- [ ] Understand the new data model (see `FIRESTORE_INDEXES_GUIDE.md`)
- [ ] Review the reconciliation script
- [ ] Check all documentation is up to date

### 2. Backup Current State
```bash
# Export current Firestore data (IMPORTANT!)
gcloud firestore export gs://[YOUR-BUCKET]/backups/pre-premium-fix-$(date +%Y%m%d)

# Save current function logs
cd functions
firebase functions:log > ../logs-pre-deployment-$(date +%Y%m%d).txt
```

### 3. Test Environment Setup
- [ ] Ensure you have a Firebase test project
- [ ] Create test users in sandbox environment
- [ ] Have Apple sandbox test accounts ready
- [ ] Verify MailerLite API key is configured

### 4. Create Firestore Indexes
**IMPORTANT**: Create indexes BEFORE deploying code to prevent downtime.

#### Option A: Via Firebase Console (Recommended for First Time)
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Navigate to **Firestore Database** → **Indexes**
3. Create these indexes:

| Collection | Field | Order |
|------------|-------|-------|
| users | `entitlements.originalTransactionId` | Ascending |
| users | `entitlements.ownershipKey` | Ascending |
| users | `entitlements.subscription.originalTransactionId` | Ascending |
| users | `entitlements.subscription.ownershipKey` | Ascending |
| webhookMisses | `status` | Ascending |
| webhookMisses | `timestamp` | Descending |

#### Option B: Via firestore.indexes.json
```bash
# Update firestore.indexes.json with new indexes (see FIRESTORE_INDEXES_GUIDE.md)
firebase deploy --only firestore:indexes

# WAIT for indexes to build (check Firebase Console)
# This can take 10-60 minutes depending on data size
```

- [ ] All indexes created
- [ ] All indexes show status: **Enabled** (not Building)

---

## Deployment Steps

### Phase 1: Deploy Cloud Functions (Main Fix)

#### Step 1.1: Deploy to Staging (If Available)
```bash
cd functions
npm install
npm run build

# Deploy to staging environment first
firebase use staging  # If you have a staging project
firebase deploy --only functions
```

- [ ] Functions deployed successfully
- [ ] No deployment errors in logs

#### Step 1.2: Test Staging Environment
Run through [Testing Checklist](#testing-checklist) on staging.

- [ ] All tests passed on staging
- [ ] No errors in function logs
- [ ] Metrics appearing in Cloud Logging

#### Step 1.3: Deploy to Production
```bash
firebase use production  # Or your production project alias
firebase deploy --only functions:iapVerify,functions:appStoreWebhook

# Wait for deployment to complete (typically 2-5 minutes)
```

- [ ] Production functions deployed
- [ ] Functions showing as **Active** in Firebase Console
- [ ] No deployment errors

#### Step 1.4: Verify Deployment
```bash
# Check function logs immediately after deployment
firebase functions:log --only iapVerify,appStoreWebhook

# Should see startup logs, no errors
```

- [ ] Functions started successfully
- [ ] No immediate errors in logs

---

### Phase 2: Data Reconciliation

#### Step 2.1: Dry Run Reconciliation Script
```bash
cd admin-scripts
node scripts/reconcile-premium-users.js --dry-run --limit=10
```

**Expected Output**:
- Shows which users would be updated
- Lists missing fields that would be added
- No actual changes made

- [ ] Dry run completed without errors
- [ ] Output looks reasonable
- [ ] Number of affected users is as expected

#### Step 2.2: Reconcile Small Batch
```bash
# Process first 50 users
node scripts/reconcile-premium-users.js --limit=50
```

- [ ] 50 users processed successfully
- [ ] Check updated users in Firestore Console
- [ ] Verify fields were added correctly

#### Step 2.3: Full Reconciliation
```bash
# Process all affected users
node scripts/reconcile-premium-users.js
```

**Monitor carefully**:
- Watch for errors in output
- Check Firestore usage in Firebase Console
- Verify write operations are completing

- [ ] All users processed
- [ ] Reconciliation report saved
- [ ] No critical errors

#### Step 2.4: Verify Reconciliation
```bash
# Check the generated report
cat admin-scripts/reconciliation-report-*.json
```

- [ ] All users updated successfully
- [ ] Orphaned webhooks matched
- [ ] Report looks correct

---

### Phase 3: Communication & Remediation

#### Step 3.1: Identify Affected Users
Run query to find users who paid but didn't get Premium:

```javascript
// In Firebase Console or script
const affectedUsers = await db.collection('users')
  .where('reconciledAt', '!=', null)
  .where('accountStatus', '==', 'Premium Member')
  .get();

// Export email list for communication
const emails = affectedUsers.docs.map(doc => doc.data().email);
console.log('Affected users:', emails);
```

- [ ] Affected users identified
- [ ] Email list exported
- [ ] Count matches expected number

#### Step 3.2: Send Communication to Affected Users
**Email Template**:

```
Subject: Your Premium Access Has Been Restored

Dear [Name],

We recently identified and resolved a technical issue that prevented some Premium 
upgrades from being properly activated. We've now corrected this issue, and your 
Premium membership is fully active.

What This Means:
✅ Your Premium access has been restored
✅ Your subscription dates have been corrected
✅ All Premium features are now available

As an apology for any inconvenience, we've added [optional: 1 week free] to your 
subscription.

If you have any questions, please contact our support team.

Thank you for your patience and for being a valued ProsperPro member!

Best regards,
The ProsperPro Team
```

- [ ] Email drafted and approved
- [ ] Emails sent to affected users
- [ ] Support team briefed on the issue

#### Step 3.3: Compensation (Optional)
If offering compensation (e.g., extra time, credits):

```javascript
// Script to add 1 week to affected users' subscriptions
const affectedSnapshot = await db.collection('users')
  .where('reconciledAt', '!=', null)
  .get();

for (const doc of affectedSnapshot.docs) {
  const userData = doc.data();
  const currentExpiry = userData.entitlements?.premiumUntil?.toDate();
  
  if (currentExpiry) {
    const newExpiry = new Date(currentExpiry);
    newExpiry.setDate(newExpiry.getDate() + 7); // Add 7 days
    
    await doc.ref.update({
      'entitlements.premiumUntil': admin.firestore.Timestamp.fromDate(newExpiry),
      'entitlements.subscription.expiresAt': admin.firestore.Timestamp.fromDate(newExpiry),
      'compensationApplied': true,
      'compensationDays': 7
    });
  }
}
```

- [ ] Compensation script prepared
- [ ] Tested on staging/test users
- [ ] Applied to affected users
- [ ] Verified in Firestore

---

## Testing Checklist

### Automated Tests

#### Test 1: New Purchase Flow
```bash
# In your app's test environment
1. Create new test user
2. Initiate Premium purchase in iOS sandbox
3. Complete purchase
4. Verify in Firestore:
   - entitlements.originalTransactionId exists
   - entitlements.ownershipKey exists
   - entitlements.subscription.active = true
   - accountStatus = "Premium Member"
```

- [ ] Purchase completes successfully
- [ ] All fields saved correctly
- [ ] User has Premium access immediately

#### Test 2: Webhook Processing
```bash
# Trigger test webhook from Apple
# (Use Apple's test notification tool in App Store Connect)

1. Send test SUBSCRIBED notification
2. Check function logs:
   firebase functions:log --only appStoreWebhook

3. Verify user found with all fallback queries
4. Check user document updated
```

- [ ] Webhook received
- [ ] User found via primary or fallback query
- [ ] User entitlements updated
- [ ] No errors in logs

#### Test 3: Renewal Webhook
```bash
# Wait for renewal or send test DID_RENEW notification

1. Trigger renewal webhook
2. Check logs for "Subscription already up-to-date" (idempotency)
3. Verify expiry date extended
```

- [ ] Renewal processed
- [ ] Idempotency working (duplicate webhook handled)
- [ ] Expiry date updated correctly

#### Test 4: Orphaned Webhook Handling
```bash
# Send webhook for transaction not in database

1. Send webhook with fake transaction ID
2. Check logs for "CRITICAL: No user found"
3. Verify webhookMisses collection has entry
```

- [ ] Orphaned webhook detected
- [ ] Logged to webhookMisses collection
- [ ] Metric logged for monitoring

### Manual Verification Tests

#### Test 5: Existing User Check
```bash
# Pick a real premium user
1. Open user document in Firestore Console
2. Verify presence of:
   - entitlements.originalTransactionId
   - entitlements.ownershipKey
   - entitlements.productId
   - entitlements.platform
   - accountStatus = "Premium Member"
```

- [ ] All fields present
- [ ] Values look correct
- [ ] No data corruption

#### Test 6: Metrics and Logging
```bash
# Check Cloud Logging for metrics
1. Go to Cloud Console → Logging
2. Search for: "METRIC: premium_grant_success"
3. Verify structured logs appearing
4. Check for error metrics
```

- [ ] Metrics appearing in logs
- [ ] Structured format correct
- [ ] Error metrics logging (if any errors)

---

## Monitoring Setup

### 1. Create Log-Based Metrics

#### Metric 1: Premium Grant Success Rate
```
Filter:
jsonPayload.metric="premium_grant_success"

Metric Name: premium_grant_success_count
Type: Counter
```

#### Metric 2: Webhook Orphan Rate
```
Filter:
jsonPayload.metric="appstore_orphan_notification"

Metric Name: webhook_orphan_count
Type: Counter
```

#### Metric 3: IAP Verification Failures
```
Filter:
jsonPayload.metric="iap_verification_failed"

Metric Name: iap_verification_failure_count
Type: Counter
```

- [ ] All metrics created
- [ ] Metrics showing data

### 2. Create Alerts

#### Alert 1: High Webhook Orphan Rate
```
Condition: webhook_orphan_count > 5 in 1 hour
Notification: Email to dev team
```

#### Alert 2: IAP Verification Failures
```
Condition: iap_verification_failure_count > 10 in 1 hour
Notification: Email + Slack
```

- [ ] Alerts configured
- [ ] Notification channels tested
- [ ] Alert thresholds appropriate

### 3. Dashboard Creation
Create a custom dashboard showing:
- Premium grants per day
- Webhook processing success rate
- Orphaned webhook count
- IAP verification failures

- [ ] Dashboard created
- [ ] Showing real-time data
- [ ] Shared with team

---

## Rollback Plan

### If Critical Issues Arise

#### Option 1: Quick Rollback (Code Only)
```bash
# Revert to previous Cloud Functions deployment
firebase functions:log  # Get previous deployment version
firebase rollback functions:iapVerify [VERSION]
firebase rollback functions:appStoreWebhook [VERSION]
```

#### Option 2: Full Rollback (Code + Data)
```bash
# Restore Firestore from backup
gcloud firestore import gs://[YOUR-BUCKET]/backups/pre-premium-fix-[DATE]

# Note: This will lose any new data created after backup
# Consider selective restoration instead
```

#### Option 3: Selective Data Rollback
```javascript
// Script to remove reconciliation changes
const reconciledSnapshot = await db.collection('users')
  .where('reconciledBy', '==', 'reconcile-premium-users.js')
  .get();

for (const doc of reconciledSnapshot.docs) {
  await doc.ref.update({
    'entitlements.originalTransactionId': admin.firestore.FieldValue.delete(),
    'entitlements.ownershipKey': admin.firestore.FieldValue.delete(),
    'reconciledAt': admin.firestore.FieldValue.delete(),
    'reconciledBy': admin.firestore.FieldValue.delete()
  });
}
```

---

## Post-Deployment Monitoring

### Week 1: Active Monitoring
- [ ] Check function logs daily
- [ ] Monitor webhook_orphan_count metric
- [ ] Watch for user support tickets
- [ ] Verify all new purchases working
- [ ] Check reconciliation report for new issues

### Week 2-4: Regular Monitoring
- [ ] Check metrics 2-3 times per week
- [ ] Review any orphaned webhooks
- [ ] Monitor support ticket trends
- [ ] Verify subscription renewals working

### Month 2+: Standard Monitoring
- [ ] Weekly review of metrics
- [ ] Monthly orphaned webhook audit
- [ ] Quarterly data integrity check

---

## Success Criteria

### Immediate (Day 1)
- [ ] Functions deployed without errors
- [ ] Indexes built and enabled
- [ ] New purchases working end-to-end
- [ ] Webhooks processing successfully

### Short Term (Week 1)
- [ ] All affected users reconciled
- [ ] Zero orphaned webhooks (or < 1% rate)
- [ ] No support tickets about Premium access issues
- [ ] Metrics showing healthy operation

### Long Term (Month 1+)
- [ ] 100% webhook success rate (or > 99%)
- [ ] No manual reconciliation needed
- [ ] Subscription renewals working automatically
- [ ] Premium user base growing steadily

---

## Troubleshooting

### Issue: Indexes Not Building
**Symptoms**: "The query requires an index" errors

**Solutions**:
1. Check index build status in Firebase Console
2. Verify no field type conflicts in existing data
3. Try creating indexes manually via Console
4. Contact Firebase support if stuck for > 2 hours

### Issue: Webhook Still Can't Find Users
**Symptoms**: "No user found for transaction" in logs

**Possible Causes**:
1. User created before fix deployed
2. Transaction ID mismatch
3. Indexes not fully built yet

**Solutions**:
1. Run reconciliation script on that specific user
2. Check webhookMisses collection for details
3. Manually verify transaction ID in iapOwnership collection

### Issue: Reconciliation Script Errors
**Symptoms**: Script crashes or shows errors

**Solutions**:
1. Check Firebase Admin SDK credentials
2. Verify Firestore permissions
3. Run with --limit=1 to isolate issue
4. Check specific user document causing error

---

## Stakeholder Communication

### Development Team
- [ ] Technical details shared
- [ ] Monitoring access granted
- [ ] On-call rotation updated

### Product/Management
- [ ] Non-technical summary provided
- [ ] Impact metrics shared
- [ ] Timeline communicated

### Customer Support
- [ ] Issue explanation provided
- [ ] Talking points for user inquiries
- [ ] Escalation path defined

---

## Final Verification

Before considering deployment complete:

- [ ] All checklist items completed
- [ ] Tests passing in production
- [ ] Monitoring and alerts active
- [ ] Affected users communicated with
- [ ] Documentation updated
- [ ] Team trained on new monitoring
- [ ] Rollback plan tested and ready
- [ ] Post-mortem scheduled (if applicable)

---

## Documentation and Knowledge Transfer

- [ ] Update internal wiki/docs
- [ ] Record deployment notes in changelog
- [ ] Share lessons learned with team
- [ ] Update runbooks for support team
- [ ] Archive all deployment artifacts

---

## Timeline Estimates

| Phase | Estimated Time | Dependencies |
|-------|---------------|--------------|
| Pre-deployment prep | 1-2 hours | Review, backups |
| Index creation | 10-60 minutes | Data size |
| Function deployment | 5-10 minutes | Tests passed |
| Reconciliation dry run | 5-10 minutes | Functions deployed |
| Full reconciliation | 10-30 minutes | User count |
| Testing & verification | 30-60 minutes | All above |
| User communication | Variable | Email system |
| **Total** | **2-4 hours** | Sequential |

---

**Last Updated**: 2025-11-17  
**Version**: 1.0  
**Author**: AI Assistant

---

## Quick Reference Commands

```bash
# Pre-deployment backup
gcloud firestore export gs://[BUCKET]/backups/pre-fix-$(date +%Y%m%d)

# Deploy indexes
firebase deploy --only firestore:indexes

# Deploy functions
firebase deploy --only functions:iapVerify,functions:appStoreWebhook

# Dry run reconciliation
node admin-scripts/scripts/reconcile-premium-users.js --dry-run

# Full reconciliation
node admin-scripts/scripts/reconcile-premium-users.js

# Check logs
firebase functions:log --only iapVerify,appStoreWebhook

# Monitor metrics
gcloud logging read "jsonPayload.metric=~\"premium.*\"" --limit 50 --format json
```

