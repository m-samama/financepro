# Manual Premium Upgrade Guide - Firebase Console

## ⚠️ Critical Issue: Incomplete Manual Upgrades

When manually upgrading users to Premium in Firebase Console, you **MUST update MULTIPLE fields** for it to work properly. Updating only `accountStatus` is NOT sufficient!

---

## Why Users Don't Get Premium Access

The app checks **4 different conditions** to determine if a user has premium access:

```dart
// From EntitlementsService (lines 62-82)
1. entitlements.premium = true
2. entitlements.subscription.active = true + valid expiresAt
3. entitlements.premiumUntil = valid future timestamp
4. accountStatus = "Premium Member"

// User is premium if ANY of these are true
```

**Problem**: If you only update `accountStatus` to "Premium Member" and don't set the `entitlements` fields, the app might not recognize the upgrade properly due to:
- Cached data from previous state
- Missing nested fields that the app checks
- Timestamp validation failing

---

## ✅ Correct Way to Manually Upgrade Users

### Method 1: Complete Manual Upgrade (Recommended)

Go to Firebase Console → Firestore → `users` collection → Select user document

**Update/Add ALL these fields:**

```javascript
{
  accountStatus: "Premium Member",
  premiumGrantedAt: [Click "Server timestamp"],
  entitlements: {
    premium: true,
    premiumMeta: {
      productId: "manual_grant",
      platform: "manual",
      verifiedAt: [Click "Server timestamp"]
    },
    // Alternative: Use premiumUntil for time-limited access
    premiumUntil: [Select timestamp 1 year from now],
    subscription: {
      active: true,
      plan: "manual",
      platform: "manual",
      productId: "manual_grant",
      verifiedAt: [Click "Server timestamp"],
      expiresAt: [Select timestamp 1 year from now],
      autoRenewing: false
    }
  }
}
```

### Method 2: Lifetime Premium (Simple)

```javascript
{
  accountStatus: "Premium Member",
  premiumGrantedAt: [Server timestamp],
  entitlements: {
    premium: true,
    premiumMeta: {
      productId: "manual_lifetime",
      platform: "manual",
      verifiedAt: [Server timestamp]
    }
  }
}
```

### Method 3: Time-Limited Premium (e.g., 1 month free)

```javascript
{
  accountStatus: "Premium Member",
  premiumGrantedAt: [Server timestamp],
  entitlements: {
    subscription: {
      active: true,
      plan: "promotional",
      platform: "manual",
      productId: "manual_promo",
      verifiedAt: [Server timestamp],
      expiresAt: [Timestamp 1 month from now],
      autoRenewing: false
    },
    premiumUntil: [Timestamp 1 month from now]
  }
}
```

---

## 🔧 After Manually Upgrading a User

### Force App to Refresh (User's Side)

The user needs to:
1. **Force close the app** (swipe up from app switcher)
2. **Reopen the app**
3. **Pull to refresh** on the dashboard

OR

1. **Log out** from Settings
2. **Log back in**

### Backend Verification

Check that the update was successful:

```javascript
// In Firebase Console, verify user document has:
✅ accountStatus: "Premium Member"
✅ entitlements.premium: true 
   OR entitlements.subscription.active: true
✅ Timestamps are valid (not expired)
```

---

## 🐛 Troubleshooting: User Still Shows Standard

### Issue 1: Cache Not Cleared

**Symptom**: User document is correct in Firebase, but app still shows Standard

**Solution**:
1. User must **completely close** the app (not just minimize)
2. User must **log out and log back in**
3. Check device network connection (airplane mode will use cached data)

### Issue 2: Missing Nested Fields

**Symptom**: `accountStatus` is "Premium Member" but still no access

**Solution**: Check if `entitlements.premium` or `entitlements.subscription.active` is set

```javascript
// Bad (won't work reliably):
{
  accountStatus: "Premium Member"
  // Missing entitlements!
}

// Good:
{
  accountStatus: "Premium Member",
  entitlements: {
    premium: true  // This is critical!
  }
}
```

### Issue 3: Expired Timestamps

**Symptom**: Premium access works briefly then stops

**Solution**: Check `entitlements.premiumUntil` and `entitlements.subscription.expiresAt`

```javascript
// Make sure timestamps are in the FUTURE:
premiumUntil: Timestamp(2026, 1, 1)  // ✅ Good
premiumUntil: Timestamp(2024, 1, 1)  // ❌ Expired!
```

---

## 📊 Verification Checklist

After manual upgrade, verify:

- [ ] `accountStatus` = "Premium Member"
- [ ] `entitlements.premium` = true OR `entitlements.subscription.active` = true
- [ ] If using subscription: `entitlements.subscription.expiresAt` is a future date
- [ ] If using premiumUntil: `entitlements.premiumUntil` is a future date
- [ ] User force-closed and reopened the app OR logged out/in
- [ ] Check app logs for premium status: Search for "Premium status check"

---

## 🔍 How to Debug Premium Status

### In Firebase Console

1. Go to Firestore → `users` collection
2. Find the user's document
3. Check these fields:

```
accountStatus: "Premium Member" ✅
entitlements {
  premium: true ✅
  OR
  subscription {
    active: true ✅
    expiresAt: [future date] ✅
  }
}
```

### In App (Developer Mode)

Add this debug code temporarily to check what the app sees:

```dart
// In any screen, add:
EntitlementsService.instance.debugPremiumStatus();
// Check Xcode/Android Studio console for output
```

---

## 🎯 Quick Reference: Minimum Required Fields

### For Lifetime Premium:
```javascript
{
  accountStatus: "Premium Member",
  entitlements: {
    premium: true
  }
}
```

### For Subscription Premium:
```javascript
{
  accountStatus: "Premium Member",
  entitlements: {
    subscription: {
      active: true,
      expiresAt: [future timestamp]
    },
    premiumUntil: [future timestamp]
  }
}
```

---

## ⚠️ Common Mistakes to Avoid

1. **❌ Only updating `accountStatus`**
   - Must also update `entitlements.premium` or `entitlements.subscription`

2. **❌ Using past timestamps**
   - `expiresAt` and `premiumUntil` must be in the future

3. **❌ Setting `active: false`**
   - Must be `active: true` for subscription-based premium

4. **❌ Not telling user to restart app**
   - User must force close and reopen, or log out/in

5. **❌ Typos in field names**
   - Field names are case-sensitive: `premium` not `Premium`

---

## 📞 Support Response Template

When a user reports not getting Premium access after manual upgrade:

```
Hi [User],

I've checked your account and manually upgraded you to Premium Member. 
To see the changes, please:

1. Completely close the ProsperPro app (swipe up from app switcher)
2. Reopen the app
3. Pull down to refresh on the dashboard

OR

1. Go to Settings → Log Out
2. Log back in

Your Premium access should now be active. If you still don't see it after 
following these steps, please let me know and include a screenshot of your 
Settings screen.

Thank you for your patience!
```

---

## 🔄 Automated Alternative (Recommended for Future)

Instead of manual upgrades, consider creating a Cloud Function:

```typescript
// functions/src/index.ts
export const grantPremiumAccess = onCall(async (request) => {
  // Admin-only function to grant premium
  const { userId, durationType } = request.data;
  
  // Validate admin
  // ... auth check ...
  
  await admin.firestore().collection('users').doc(userId).update({
    accountStatus: 'Premium Member',
    premiumGrantedAt: admin.firestore.FieldValue.serverTimestamp(),
    entitlements: {
      premium: true,
      premiumMeta: {
        productId: 'admin_grant',
        platform: 'admin',
        verifiedAt: admin.firestore.FieldValue.serverTimestamp()
      }
    }
  });
  
  return { success: true };
});
```

---

**Last Updated**: 2025-11-18  
**Version**: 1.0

**Related Docs**:
- `PREMIUM_UPGRADE_FIX_SUMMARY.md` - Automatic IAP upgrade fix
- `lib/core/services/entitlements_service.dart` - Premium checking logic

