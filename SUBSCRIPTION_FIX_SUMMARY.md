# Subscription System Fix & Hardening Summary

## 🚨 Critical Fix Implemented
**Root Cause:** The system was persisting the transient `transactionId` instead of the immutable `originalTransactionId` for subscriptions. This caused webhook failures on renewal because the renewal `transactionId` differs from the initial one.

**Fix:** 
1.  **Backend (`verifyApple`):** Now correctly extracts and returns `originalTransactionId` from StoreKit 2 receipts.
2.  **Self-Healing Webhook:** `processAppStoreNotification` now attempts to find users by `originalTransactionId`. If that fails, it performs a fallback search using `transactionId` (the "wrong" ID) and **automatically repairs** the user's record if found.
3.  **Client Hardening:** 
    *   Added `appAccountToken` (deterministic UUID based on User ID) to purchases for robust StoreKit 2 user matching.
    *   **Strict Finish Transaction:** The app now waits for backend verification before completing the transaction. It will **NOT** complete the transaction if a network error occurs, ensuring it retries on the next app launch (preventing "ghost" purchases).

---

## 🏗️ Architecture & Flow

```ascii
[ Client App ]                                      [ Cloud Functions ]                               [ Firestore ]
      |                                                     |                                               |
      | --- 1. buyPremiumProduct(product) ----------------> |                                               |
      |     (includes appAccountToken)                      |                                               |
      |                                                     |                                               |
      | <-- 2. Purchase Success (StoreKit 2) -------------- |                                               |
      |                                                     |                                               |
      | --- 3. Call 'iapVerify' --------------------------> |                                               |
      |                                                     | -- 4. Verify with Apple (Shared Secret) -->   |
      |                                                     |    (Extract originalTransactionId)            |
      |                                                     |                                               |
      |                                                     | -- 5. Write Entitlements -------------------> | (Write users/{uid})
      |                                                     |    (Key: apple_sub_{originalTransactionId})   |
      |                                                     |                                               |
      | <-- 6. Return { success: true } ------------------- |                                               |
      |                                                     |                                               |
      | --- 7. InAppPurchase.completePurchase() ----------> | (Transaction Removed from Queue)              |
      |                                                     |                                               |
      
[ Apple Server ]                                            |                                               |
      |                                                     |                                               |
      | --- 8. Webhook (RENEWAL) -------------------------> |                                               |
      |                                                     | -- 9. Lookup User by originalTransactionId -> |
      |                                                     |    (Fallback: Search by transactionId & Heal) |
      |                                                     |                                               |
      |                                                     | -- 10. Update Expiry Date ------------------> |
```

---

## 🛠️ Data Repair & Migration

A proactive migration tool `migrateBadOriginalTransactionIds` has been added to `functions/src/index.ts`.

**To run the migration (dry run):**
```bash
firebase functions:call migrateBadOriginalTransactionIds --data '{"dryRun": true, "limit": 100}'
```

**To execute repairs:**
```bash
firebase functions:call migrateBadOriginalTransactionIds --data '{"dryRun": false, "limit": 100}'
```

This script:
1.  Scans users with active iOS subscriptions.
2.  Re-verifies their stored receipt with Apple.
3.  Compares the stored ID with the *real* `originalTransactionId`.
4.  If they differ, it atomically updates the user record to use the correct ID.

---

## 🔒 Firestore Schema (Enforced)

**User Entitlements:** `users/{uid}`
```json
{
  "entitlements": {
    "originalTransactionId": "2000000...", // IMMUTABLE SOURCE OF TRUTH
    "ownershipKey": "apple_sub_2000000...",
    "subscription": {
      "active": true,
      "originalTransactionId": "2000000...",
      "expiresAt": "Timestamp",
      "productId": "premium_monthly",
      "platform": "ios"
    }
  }
}
```

**Ownership Link:** `iapOwnership/apple_sub_{originalTransactionId}`
```json
{
  "uid": "user_123",
  "originalTransactionId": "2000000...",
  "receipt": "..."
}
```

---

## ✅ Next Steps

1.  **Deploy Functions:**
    ```bash
    firebase deploy --only functions
    ```
2.  **Release App Update:**
    Deploy the updated Flutter app (Version `2.5.4+1` recommended) to ensure new purchases use `appAccountToken` and the safe transaction completion logic.
3.  **Run Migration:**
    Execute the migration script to repair existing users.
