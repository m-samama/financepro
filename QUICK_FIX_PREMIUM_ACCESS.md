# QUICK FIX: Grant Premium Access to Users

**Problem**: User paid but shows "Standard Member" in app  
**Solution**: Use new Cloud Function to properly set all required fields

---

## 🚀 Quick Deploy (First Time Only)

```bash
cd functions
firebase deploy --only functions:grantPremiumAccessManual
```

⏱️ Takes ~2-3 minutes

---

## ⚡ Grant Premium Access (Every Time)

### Step 1: Get User ID

**In Firebase Console:**
1. Go to **Authentication**
2. Search for user by email
3. Copy the **User UID** (e.g., `abc123xyz789`)

### Step 2: Run Cloud Function

**In Firebase Console:**
1. Go to **Functions** → `grantPremiumAccessManual`
2. Click **⋮** (3 dots) → **Test function**
3. Paste this JSON:

**For Lifetime Premium (Permanent):**
```json
{
  "userId": "PASTE_USER_UID_HERE",
  "durationType": "lifetime",
  "reason": "Customer support - payment verified"
}
```

**For Time-Limited (e.g., 30-day trial):**
```json
{
  "userId": "PASTE_USER_UID_HERE",
  "durationType": "subscription",
  "duration": 30,
  "reason": "30-day promotional trial"
}
```

4. Click **Run test**
5. Wait for ✅ "Success" message

### Step 3: Verify in Firestore

1. Go to **Firestore Database** → `users` collection
2. Find user's document
3. Check that these fields exist:
   - ✅ `accountStatus`: "Premium Member"
   - ✅ `entitlements.premium`: true (or `entitlements.subscription.active`: true)

### Step 4: Tell User to Restart App

**Copy-paste this message:**
```
Hi! I've granted you Premium Member access. To activate it:

1. Completely close the ProsperPro app (swipe up from app switcher)
2. Reopen the app
3. Your Premium features should now be active

If you still don't see it, try logging out and back in.

Thank you!
```

---

## ✅ Done!

User should now have Premium access after restarting the app.

---

## 🐛 If It Doesn't Work

### Check 1: Firestore was updated
- Go to Firestore → `users` → user's document
- Verify `entitlements.premium` = true

### Check 2: User fully restarted app
- Must force close (not just minimize)
- Or log out and log back in

### Check 3: Function logs
```bash
firebase functions:log --only grantPremiumAccessManual --limit 5
```

Look for errors

### Check 4: User has network connection
- App may be using cached data
- Connect to WiFi and restart app

---

## 📋 Common Scenarios

### Scenario 1: iOS purchase processed, no access
```json
{
  "userId": "USER_UID",
  "durationType": "lifetime",
  "reason": "iOS purchase verified but entitlements not updated"
}
```

### Scenario 2: Give influencer 90-day trial
```json
{
  "userId": "USER_UID",
  "durationType": "subscription",
  "duration": 90,
  "reason": "Influencer partnership - 90-day trial"
}
```

### Scenario 3: Compensation for bug
```json
{
  "userId": "USER_UID",
  "durationType": "subscription",
  "duration": 30,
  "reason": "Compensation for app bug - free month"
}
```

---

## ⚠️ DO NOT Use Old Method

**❌ OLD (Don't use):**
- Manually editing Firestore fields
- Only setting `accountStatus` field
- This causes the issue!

**✅ NEW (Always use):**
- Use `grantPremiumAccessManual` Cloud Function
- Sets ALL required fields automatically
- 99% success rate

---

**Need more details?** See `HOW_TO_GRANT_PREMIUM_ACCESS.md`

**Last Updated**: 2025-11-18

