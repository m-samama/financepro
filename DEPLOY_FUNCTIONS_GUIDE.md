# 🚀 How to Deploy Firebase Functions - Step-by-Step Guide

## ✅ **Prerequisites Check**

Before deploying, verify you have:

1. **Firebase CLI installed** ✅ (You have version 14.12.0)
2. **Logged into Firebase** (check with `firebase login:list`)
3. **Correct project selected** (check with `firebase projects:list`)

---

## 📋 **Step-by-Step Deployment**

### **Step 1: Navigate to Project Root**

```bash
cd "/Users/larrycombs/Desktop/Wild Code File/financetracker_pro"
```

---

### **Step 2: Verify Firebase Login**

```bash
firebase login:list
```

**Expected output:**
```
✔  larrycombs@gmail.com (current)
```

**If not logged in:**
```bash
firebase login
```

---

### **Step 3: Verify Correct Project**

```bash
firebase use
```

**Expected output:**
```
Now using project finance-tracker-pro1
```

**If wrong project:**
```bash
firebase use finance-tracker-pro1
```

---

### **Step 4: Check Shared Secret Configuration** ⚠️ **IMPORTANT**

Subscriptions require Apple Shared Secret. Check if it's configured:

```bash
firebase functions:config:get
```

**Look for:**
- `app.apple_shared_secret` OR
- `APPLE_SHARED_SECRET`

**If missing, set it:**
```bash
firebase functions:config:set app.apple_shared_secret="YOUR_SECRET_FROM_APP_STORE_CONNECT"
```

**To get your shared secret:**
1. Go to [App Store Connect](https://appstoreconnect.apple.com)
2. Navigate to your app → **App Information** → **App-Specific Shared Secret**
3. Copy the secret (or generate a new one)

---

### **Step 5: Build TypeScript** (Automatic, but verify)

The deployment script automatically builds TypeScript, but you can verify manually:

```bash
cd functions
npm run build
```

**Expected output:**
```
> functions@ build
> tsc

✅ No errors
```

**If errors occur:**
- Fix TypeScript errors first
- Common issues: missing imports, type errors

---

### **Step 6: Deploy Functions** 🚀

**Option A: Deploy All Functions** (Recommended for first deployment)
```bash
cd functions
npm run deploy
```

**OR**

**Option B: Deploy Only iapVerify Function** (Faster, targeted)
```bash
cd functions
npm run build
firebase deploy --only functions:iapVerify
```

**Expected output:**
```
✔  functions[iapVerify(us-central1)] Successful update operation.
✔  Deploy complete!
```

**Deployment takes:** ~2-5 minutes

---

### **Step 7: Verify Deployment**

**Check function status:**
```bash
firebase functions:list
```

**Expected output:**
```
✔  iapVerify
   Location: us-central1
   Runtime: nodejs22
   Trigger: HTTPS Callable
```

**View recent logs:**
```bash
firebase functions:log --only iapVerify --limit 10
```

---

## 🔍 **Troubleshooting**

### **Error: "Functions directory not found"**
```bash
# Make sure you're in the project root
cd "/Users/larrycombs/Desktop/Wild Code File/financetracker_pro"
# Then navigate to functions
cd functions
```

### **Error: "Permission denied"**
```bash
# Re-authenticate
firebase login --reauth
```

### **Error: "Project not found"**
```bash
# Set the correct project
firebase use finance-tracker-pro1
```

### **Error: "Build failed"**
```bash
# Check TypeScript errors
cd functions
npm run build
# Fix any errors shown
```

### **Error: "Deployment timeout"**
- This is normal for first deployment (can take 5-10 minutes)
- Wait for completion
- Check Firebase Console → Functions for status

---

## ✅ **Deployment Success Checklist**

After deployment, verify:

- [ ] Function appears in Firebase Console → Functions
- [ ] Function status shows "Active"
- [ ] No errors in Firebase Console → Functions → Logs
- [ ] Can see function URL in Firebase Console

---

## 🧪 **Test After Deployment**

1. **Make a test purchase** in Sandbox/TestFlight
2. **Watch logs in real-time:**
   ```bash
   firebase functions:log --only iapVerify --follow
   ```
3. **Check for these success messages:**
   - ✅ "JWT transaction validation passed"
   - ✅ "Product ID mismatch resolved"
   - ✅ "Firestore write verified successfully"

---

## 📊 **Quick Reference Commands**

```bash
# Deploy all functions
cd functions && npm run deploy

# Deploy only iapVerify
cd functions && npm run build && firebase deploy --only functions:iapVerify

# View logs
firebase functions:log --only iapVerify

# Check config
firebase functions:config:get

# Set shared secret
firebase functions:config:set app.apple_shared_secret="YOUR_SECRET"
```

---

## 🎯 **What Gets Deployed**

The deployment includes:
- ✅ Updated `iapVerify` function with flexible product ID matching
- ✅ Enhanced logging for debugging
- ✅ Idempotency checks
- ✅ Firestore write verification

**Deployment size:** ~500KB - 2MB (compressed)

---

## ⚠️ **Important Notes**

1. **Zero Downtime:** Firebase Functions deployments are zero-downtime. Existing requests continue to use the old version until new version is active.

2. **Rollback:** If something goes wrong, you can rollback:
   ```bash
   firebase functions:delete iapVerify
   # Then redeploy previous version from git
   ```

3. **Cost:** Each deployment uses minimal resources. No additional cost beyond normal function execution.

---

**Ready to deploy?** Run Step 6 and monitor the output! 🚀

