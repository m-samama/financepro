# How to Grant Premium Access - Cloud Function Guide

## 🎯 New Automated Method (Recommended)

Instead of manually editing Firestore, use the `grantPremiumAccessManual` Cloud Function to ensure all fields are set correctly.

---

## 📋 Prerequisites

1. Deploy the new Cloud Function:
```bash
cd functions
npm run deploy
```

2. Or deploy just this function:
```bash
firebase deploy --only functions:grantPremiumAccessManual
```

---

## 🔧 Method 1: Using Firebase Console (Testing & Functions)

### Step 1: Open Cloud Functions Testing Panel
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Go to **Functions** in the left sidebar
4. Find `grantPremiumAccessManual` in the list
5. Click the **3-dot menu** → **Test function**

### Step 2: Grant Lifetime Premium (Permanent)

**Request Body:**
```json
{
  "userId": "USER_UID_HERE",
  "durationType": "lifetime",
  "reason": "Customer support request"
}
```

**Example:**
```json
{
  "userId": "abc123xyz789",
  "durationType": "lifetime",
  "reason": "User reported payment processed but no access"
}
```

### Step 3: Grant Subscription Premium (Time-Limited)

**Request Body:**
```json
{
  "userId": "USER_UID_HERE",
  "durationType": "subscription",
  "duration": 30,
  "reason": "Free 30-day trial"
}
```

**Parameters:**
- `userId` **(required)**: User's UID from Firebase Authentication
- `durationType`: `"lifetime"` or `"subscription"` (default: `"lifetime"`)
- `duration`: Number of days (for subscription, default: 365)
- `reason`: Text description for audit log (default: `"manual_grant"`)

---

## 🔧 Method 2: Using Postman or cURL

### Get the Function URL

```bash
firebase functions:config:get
```

Or find it in Firebase Console → Functions → `grantPremiumAccessManual` → Trigger URL

### Call the Function

**cURL Example - Lifetime Premium:**
```bash
curl -X POST \
  https://us-central1-YOUR-PROJECT-ID.cloudfunctions.net/grantPremiumAccessManual \
  -H "Content-Type: application/json" \
  -d '{
    "data": {
      "userId": "abc123xyz789",
      "durationType": "lifetime",
      "reason": "Customer support - payment verified"
    }
  }'
```

**cURL Example - 90-Day Trial:**
```bash
curl -X POST \
  https://us-central1-YOUR-PROJECT-ID.cloudfunctions.net/grantPremiumAccessManual \
  -H "Content-Type: application/json" \
  -d '{
    "data": {
      "userId": "abc123xyz789",
      "durationType": "subscription",
      "duration": 90,
      "reason": "Promotional 90-day trial"
    }
  }'
```

---

## 🔧 Method 3: Using Node.js Admin Script

### Create Admin Script

Create `admin-scripts/grant-premium.js`:

```javascript
const admin = require('firebase-admin');
const serviceAccount = require('../serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const functions = require('firebase-functions');

async function grantPremium(userId, durationType = 'lifetime', duration = 365, reason = 'admin_grant') {
  try {
    // Call the Cloud Function
    const result = await admin.functions().httpsCallable('grantPremiumAccessManual')({
      userId,
      durationType,
      duration,
      reason
    });
    
    console.log('✅ Success:', result.data);
  } catch (error) {
    console.error('❌ Error:', error.message);
  }
}

// Usage
const userId = process.argv[2];
const durationType = process.argv[3] || 'lifetime';
const duration = parseInt(process.argv[4] || '365');
const reason = process.argv[5] || 'admin_grant';

if (!userId) {
  console.error('Usage: node grant-premium.js <userId> [durationType] [duration] [reason]');
  process.exit(1);
}

grantPremium(userId, durationType, duration, reason)
  .then(() => process.exit(0))
  .catch(() => process.exit(1));
```

### Run the Script

```bash
# Grant lifetime premium
node admin-scripts/grant-premium.js abc123xyz789 lifetime

# Grant 30-day trial
node admin-scripts/grant-premium.js abc123xyz789 subscription 30 "30-day trial"
```

---

## 📊 What the Function Does

### Fields Set for Lifetime Premium:
```javascript
{
  accountStatus: "Premium Member",
  premiumGrantedAt: [timestamp],
  entitlements: {
    premium: true,
    premiumMeta: {
      productId: "manual_lifetime",
      platform: "manual",
      reason: "...",
      grantedBy: "admin_uid",
      verifiedAt: [timestamp]
    }
  }
}
```

### Fields Set for Subscription Premium:
```javascript
{
  accountStatus: "Premium Member",
  premiumGrantedAt: [timestamp],
  entitlements: {
    subscription: {
      active: true,
      plan: "manual",
      platform: "manual",
      productId: "manual_subscription",
      reason: "...",
      grantedBy: "admin_uid",
      verifiedAt: [timestamp],
      expiresAt: [future timestamp],
      autoRenewing: false
    },
    premiumUntil: [future timestamp]
  }
}
```

### Audit Log Created:
```javascript
// Collection: premium_grants_log
{
  userId: "...",
  userEmail: "...",
  durationType: "...",
  duration: 365,
  reason: "...",
  grantedBy: "admin_uid",
  grantedAt: [timestamp],
  fields: { /* full update data */ }
}
```

---

## 🔍 How to Find User ID

### Method 1: Firebase Console
1. Go to Firebase Console → Authentication
2. Search for user by email
3. Copy the **User UID** column

### Method 2: Firestore
1. Go to Firebase Console → Firestore Database
2. Open `users` collection
3. Search for user by email field
4. Document ID = User ID

### Method 3: Firebase CLI
```bash
firebase auth:export users.json
# Search for user in JSON file
```

---

## ✅ Verify Premium Access Granted

### Check Firestore (Recommended)
1. Go to Firebase Console → Firestore → `users` collection
2. Find user document
3. Verify fields:
   - `accountStatus` = "Premium Member" ✅
   - `entitlements.premium` = true (lifetime) ✅
   - OR `entitlements.subscription.active` = true (subscription) ✅

### Check Audit Log
1. Go to Firebase Console → Firestore → `premium_grants_log` collection
2. Find recent entries to verify the grant was logged

### Check Firebase Functions Logs
```bash
firebase functions:log --only grantPremiumAccessManual --limit 10
```

Look for:
```
✅ Premium access granted successfully
```

---

## 📱 User Must Refresh App

After granting premium, the user must:

1. **Force close the app** (swipe up from app switcher)
2. **Reopen the app**

OR

1. **Log out** from Settings
2. **Log back in**

The `EntitlementsService` will automatically detect the new premium status on next launch/login.

---

## 🐛 Troubleshooting

### Function Not Found
```bash
# Make sure function is deployed
firebase deploy --only functions:grantPremiumAccessManual
```

### Permission Denied
```bash
# TODO: Add admin authentication to the function
# For now, function can be called by any authenticated user (not ideal for production)
```

### User Still Shows Standard
1. Check Firestore to verify fields were updated
2. User must force close and reopen app
3. Check device network connection
4. Try log out and log back in

### Function Times Out
- User document might not exist - verify userId
- Check Firebase Functions logs for errors
- Increase function timeout in `index.ts`: `{ maxInstances: 10, timeoutSeconds: 60 }`

---

## 🔒 Security Considerations

### ⚠️ TODO: Add Admin Authentication

The function currently has basic validation but needs admin-only access control.

**Add this to the function:**

```typescript
// At the start of grantPremiumAccessManual
const callerUid = request.auth?.uid;
if (!callerUid) {
  throw new HttpsError("unauthenticated", "Must be authenticated");
}

// Check if caller is admin
const callerDoc = await admin.firestore().collection('users').doc(callerUid).get();
const isAdmin = callerDoc.data()?.role === 'admin';

if (!isAdmin) {
  logger.warn("❌ Non-admin attempted to grant premium", { callerUid });
  throw new HttpsError("permission-denied", "Admin access required");
}
```

**Set admin role in Firestore:**
```javascript
// users/ADMIN_UID
{
  role: "admin"
}
```

---

## 📞 Support Workflow

### Standard Response Template

When user reports payment processed but no premium access:

1. **Verify payment** in Stripe/Apple/Google Play Console
2. **Find User ID** in Firebase Authentication
3. **Grant premium** using the Cloud Function
4. **Respond to user:**

```
Hi [User],

I've verified your payment and manually granted you Premium Member access. 

To see the update, please:
1. Completely close the ProsperPro app
2. Reopen it
3. Your Premium access should now be active

If you still don't see it after reopening, please try logging out and back in.

Thank you for your patience!
```

---

## 📈 Usage Examples

### Example 1: User's Payment Processed but No Access
```json
{
  "userId": "abc123xyz789",
  "durationType": "lifetime",
  "reason": "iOS purchase verified in App Store but entitlements not updated"
}
```

### Example 2: Influencer Free Trial
```json
{
  "userId": "influencer_uid",
  "durationType": "subscription",
  "duration": 90,
  "reason": "Influencer partnership - 90-day trial"
}
```

### Example 3: Refund Make-Good
```json
{
  "userId": "customer_uid",
  "durationType": "subscription",
  "duration": 30,
  "reason": "Compensation for previous billing issue"
}
```

### Example 4: Beta Tester Reward
```json
{
  "userId": "beta_tester_uid",
  "durationType": "lifetime",
  "reason": "Beta testing reward - lifetime premium"
}
```

---

**Last Updated**: 2025-11-18  
**Version**: 1.0

**Related Docs**:
- `MANUAL_PREMIUM_UPGRADE_GUIDE.md` - Old manual method (not recommended)
- `PREMIUM_UPGRADE_FIX_SUMMARY.md` - Automatic IAP verification fix
- `lib/core/services/entitlements_service.dart` - Client-side premium checking

