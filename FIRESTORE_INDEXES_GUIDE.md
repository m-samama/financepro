# Firestore Indexes and Data Model Guide

## Overview
This guide documents the Firestore data model improvements and required indexes for the IAP (In-App Purchase) system, specifically for handling premium subscriptions and webhook processing.

---

## Data Model Improvements

### User Document Structure

#### Top-Level Fields (NEW - for faster queries)
```typescript
{
  userId: string,
  email: string,
  accountStatus: "Standard Member" | "Premium Member",
  premiumGrantedAt: Timestamp,
  
  // NEW: Top-level fields for efficient querying
  entitlements: {
    // Top-level transaction identifiers for fast webhook matching
    originalTransactionId: string,      // Apple's permanent transaction ID
    ownershipKey: string,                // Our internal ownership key
    productId: string,                   // Product identifier
    platform: "ios" | "android",         // Platform identifier
    
    // Subscription details (nested for organization)
    subscription: {
      active: boolean,
      plan: "monthly" | "promotional",
      platform: "ios" | "android",
      productId: string,
      ownershipKey: string,
      originalTransactionId: string,     // Also stored here for backward compatibility
      verifiedAt: Timestamp,
      expiresAt: Timestamp,
      autoRenewing: boolean,
      promoCode?: string,
      lastVerified: Timestamp,
      lastWebhookCorrelationId: string
    },
    
    premiumUntil: Timestamp,
    premium: boolean
  },
  
  // Webhook tracking
  lastWebhookUpdate: Timestamp,
  correlationId: string
}
```

### Why Both Top-Level and Nested Fields?

**Top-Level Fields** (`entitlements.originalTransactionId`, `entitlements.ownershipKey`):
- Enable single-field Firestore queries (faster, cheaper)
- Support simple composite indexes
- Primary method for webhook user lookups

**Nested Fields** (`entitlements.subscription.originalTransactionId`):
- Backward compatibility with existing data
- Logical organization of subscription-specific data
- Fallback for webhook queries

---

## Required Firestore Indexes

### 1. Primary Webhook Lookup Index
**Collection**: `users`  
**Fields**:
- `entitlements.originalTransactionId` (Ascending)

**Purpose**: Fast user lookup when processing App Store webhooks.

**Firebase Console Command**:
```bash
# This index will be auto-created when the query runs, or create manually:
gcloud firestore indexes create \
  --collection-group=users \
  --field-config field-path=entitlements.originalTransactionId,order=ascending
```

### 2. Fallback Webhook Lookup Index (ownershipKey)
**Collection**: `users`  
**Fields**:
- `entitlements.ownershipKey` (Ascending)

**Purpose**: Fallback user lookup for webhooks if originalTransactionId query fails.

**Firebase Console Command**:
```bash
gcloud firestore indexes create \
  --collection-group=users \
  --field-config field-path=entitlements.ownershipKey,order=ascending
```

### 3. Nested Subscription Lookup Index
**Collection**: `users`  
**Fields**:
- `entitlements.subscription.originalTransactionId` (Ascending)

**Purpose**: Second fallback for legacy data structure.

**Firebase Console Command**:
```bash
gcloud firestore indexes create \
  --collection-group=users \
  --field-config field-path=entitlements.subscription.originalTransactionId,order=ascending
```

### 4. Nested Subscription OwnershipKey Index
**Collection**: `users`  
**Fields**:
- `entitlements.subscription.ownershipKey` (Ascending)

**Purpose**: Third fallback for complete coverage.

**Firebase Console Command**:
```bash
gcloud firestore indexes create \
  --collection-group=users \
  --field-config field-path=entitlements.subscription.ownershipKey,order=ascending
```

### 5. Premium Status Query Index
**Collection**: `users`  
**Fields**:
- `entitlements.subscription.active` (Ascending)
- `entitlements.subscription.expiresAt` (Descending)

**Purpose**: Efficiently query active premium users and find expiring subscriptions.

**Firebase Console Command**:
```bash
gcloud firestore indexes create \
  --collection-group=users \
  --field-config field-path=entitlements.subscription.active,order=ascending \
  --field-config field-path=entitlements.subscription.expiresAt,order=descending
```

### 6. Webhook Misses Query Index
**Collection**: `webhookMisses`  
**Fields**:
- `status` (Ascending)
- `timestamp` (Descending)

**Purpose**: Query unmatched webhooks for manual reconciliation.

**Firebase Console Command**:
```bash
gcloud firestore indexes create \
  --collection-group=webhookMisses \
  --field-config field-path=status,order=ascending \
  --field-config field-path=timestamp,order=descending
```

---

## Index Creation Methods

### Method 1: Automatic (Recommended for Development)
When you run queries that require indexes, Firebase will provide an index creation link in the error message. Click the link to auto-create the index.

### Method 2: Manual via Firebase Console
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Navigate to **Firestore Database** → **Indexes**
4. Click **Create Index**
5. Enter the collection and fields as specified above

### Method 3: Using firestore.indexes.json
Add the following to your `firestore.indexes.json` file:

```json
{
  "indexes": [
    {
      "collectionGroup": "users",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "entitlements.originalTransactionId", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "users",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "entitlements.ownershipKey", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "users",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "entitlements.subscription.originalTransactionId", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "users",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "entitlements.subscription.ownershipKey", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "users",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "entitlements.subscription.active", "order": "ASCENDING" },
        { "fieldPath": "entitlements.subscription.expiresAt", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "webhookMisses",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "status", "order": "ASCENDING" },
        { "fieldPath": "timestamp", "order": "DESCENDING" }
      ]
    }
  ],
  "fieldOverrides": []
}
```

Then deploy:
```bash
firebase deploy --only firestore:indexes
```

---

## Query Performance Optimization

### Before (Slow - Full Collection Scan)
```typescript
// ❌ No index - requires scanning all users
const users = await firestore
  .collection('users')
  .where('entitlements.subscription.active', '==', true)
  .get();
```

### After (Fast - Indexed Query)
```typescript
// ✅ With index - O(log n) lookup
const users = await firestore
  .collection('users')
  .where('entitlements.originalTransactionId', '==', transactionId)
  .limit(1)
  .get();
```

---

## Migration Strategy

### Step 1: Add Indexes (Non-Breaking)
Create all indexes via Firebase Console or `firestore.indexes.json`. This is safe to do before code deployment.

### Step 2: Deploy Code (Backward Compatible)
Deploy the updated Cloud Functions. The code includes fallback queries, so it works with both old and new data structures.

### Step 3: Backfill Data (Optional but Recommended)
Run the reconciliation script (see `RECONCILIATION_SCRIPT.md`) to update existing users with the new top-level fields.

### Step 4: Monitor
Watch Cloud Logging for:
- `appstore_orphan_notification` metrics (should decrease)
- Webhook processing times (should improve)
- Fallback query usage (should decrease after backfill)

---

## Monitoring Queries

### Check for Orphaned Webhooks
```typescript
const orphanedWebhooks = await admin.firestore()
  .collection('webhookMisses')
  .where('status', '==', 'unmatched')
  .orderBy('timestamp', 'desc')
  .limit(100)
  .get();
```

### Find Users with Missing Top-Level Fields
```typescript
const usersNeedingUpdate = await admin.firestore()
  .collection('users')
  .where('entitlements.subscription.active', '==', true)
  .get();

const missingFields = [];
usersNeedingUpdate.forEach(doc => {
  const data = doc.data();
  if (!data.entitlements?.originalTransactionId) {
    missingFields.push({
      userId: doc.id,
      email: data.email,
      hasNestedTransactionId: !!data.entitlements?.subscription?.originalTransactionId
    });
  }
});

console.log(`${missingFields.length} users need data migration`);
```

---

## Index Build Times

**Note**: Indexes can take several minutes to hours to build, depending on collection size.

- **Small collections** (< 1,000 docs): 5-10 minutes
- **Medium collections** (1,000 - 10,000 docs): 10-30 minutes  
- **Large collections** (> 10,000 docs): 30 minutes - 2 hours

Monitor build progress in Firebase Console → Firestore → Indexes.

---

## Cost Considerations

### Index Storage Costs
Each indexed field increases storage costs slightly. For the typical user document (~2KB), adding 4-5 indexes adds ~200-500 bytes per document.

**Example Cost** (for 10,000 premium users):
- Additional storage: ~5 MB
- Monthly cost: < $0.01 USD

### Query Costs
Indexed queries are **significantly cheaper** than collection scans:
- **Without index**: 10,000 document reads per query
- **With index**: 1-5 document reads per query
- **Savings**: 99.95% reduction in read operations

---

## Troubleshooting

### Error: "The query requires an index"
**Solution**: Click the provided link or manually create the index.

### Error: "Index build failed"
**Solution**: Check for field type conflicts. Ensure all `originalTransactionId` fields are strings, not numbers or mixed types.

### Webhook still can't find user
**Possible causes**:
1. User document doesn't have the transaction ID saved (missing from initial purchase)
2. Transaction ID mismatch (Apple sent different ID)
3. User was created before the fix was deployed

**Solution**: Check `webhookMisses` collection and run reconciliation script.

---

## Next Steps

1. ✅ Review this guide
2. ✅ Create indexes via Firebase Console or JSON file
3. ✅ Deploy updated Cloud Functions code
4. ⏳ Wait for indexes to build (check console)
5. ⏳ Run reconciliation script for existing users
6. ⏳ Monitor logs for improvements

---

## Related Documentation

- [RECONCILIATION_SCRIPT.md](./RECONCILIATION_SCRIPT.md) - Script to backfill existing data
- [DEPLOYMENT_CHECKLIST.md](./DEPLOYMENT_CHECKLIST.md) - Step-by-step deployment guide
- [IAP_MONITORING_GUIDE.md](./IAP_MONITORING_GUIDE.md) - Monitoring and alerting setup

---

**Last Updated**: 2025-11-17  
**Author**: AI Assistant  
**Version**: 1.0

