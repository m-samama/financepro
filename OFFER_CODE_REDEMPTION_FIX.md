# 🎟️ Offer Code Redemption Fix

**Date:** November 24, 2025  
**Issue:** Users redeeming Apple offer codes through the native redemption sheet were not receiving Premium access

---

## 🔍 ROOT CAUSE

When users redeemed Apple offer codes through the native "Redeem a Code" sheet:

1. ✅ Apple successfully processed the transaction
2. ✅ StoreKit sent a purchase update to the app
3. ❌ **The purchase arrived with `PurchaseStatus.restored` status**
4. ❌ **The app's purchase listener ignored it** (line 218-227 in `purchase_service.dart`)
5. ❌ The transaction was completed WITHOUT backend verification
6. ❌ Firestore entitlements were never updated
7. ❌ User remained as "Standard Member"

### Why This Happened

The app had logic to ignore `PurchaseStatus.restored` events unless `_isRestoring == true` (when user explicitly taps "Restore Purchases"). This prevented auto-granting premium on app launch from old transactions.

**However**, Apple's native offer code redemption also sends purchases with `restored` status, which were incorrectly ignored.

---

## ✅ THE FIX

We added offer code redemption tracking, similar to how restore operations are tracked.

### Changes Made to `lib/core/services/purchase_service.dart`

#### 1. **New State Variables** (Lines 64-82)

```dart
// Track if we're in an offer code redemption flow (Apple native redemption sheet)
bool _isRedeemingOfferCode = false;
DateTime? _offerCodeRedemptionStartedAt;

bool _recentOfferCodeRedemptionStarted() {
  if (_offerCodeRedemptionStartedAt == null) return false;
  final diff = DateTime.now().difference(_offerCodeRedemptionStartedAt!);
  return diff.inMinutes < 5; // treat events within 5 minutes as part of the redemption flow
}
```

**Purpose:** Track when a user is actively redeeming an offer code, with 5-minute window.

---

#### 2. **Updated Purchase Listener** (Lines 192-222)

**Before:**
```dart
final bool restoredButLikelyNewPurchase =
    !_isRestoring && _recentPurchaseInitiated() && p.status == PurchaseStatus.restored;
```

**After:**
```dart
// 🎟️ OFFER CODE FIX: If we're redeeming an offer code and receive a restored event, treat it as purchased
final bool offerCodeRedemption =
    _isRedeemingOfferCode && _recentOfferCodeRedemptionStarted() && p.status == PurchaseStatus.restored;
if (offerCodeRedemption) {
  print('🎟️ Reclassifying restored -> purchased due to offer code redemption flow');
  print('🎟️ Offer code redemption detected - will verify with backend');
}

final effectiveStatus = (restoredButLikelyNewPurchase || offerCodeRedemption) ? PurchaseStatus.purchased : p.status;
```

**Purpose:** Detect offer code redemptions and reclassify them as `purchased` so they go through verification.

---

#### 3. **Updated Purchase Classification** (Lines 665-669)

```dart
final bool offerCodeRedemption = _isRedeemingOfferCode && _recentOfferCodeRedemptionStarted() && isRestoredStatus;
final bool isActualRestore = (isRestoredStatus && !restoredButLikelyNewPurchase && !offerCodeRedemption) || _isRestoring;
```

**Purpose:** Ensure offer code redemptions are NOT treated as restores during verification.

---

#### 4. **Updated Success Handling** (Lines 703-740)

```dart
final wasOfferCodeRedemption = _isRedeemingOfferCode;

if (wasOfferCodeRedemption) {
  // Special handling for offer code redemptions (Apple native)
  infoMessage.value = 'Offer code redeemed! Premium unlocked.';
  TopBanner.showSuccess('🎉 Offer Redeemed!');
  TopBanner.showSuccess('🎆 Welcome to Premium!');
  
  print('🎟️ Offer code redemption completed successfully');
  
  // Clear the offer code state
  _isRedeemingOfferCode = false;
  _offerCodeRedemptionStartedAt = null;
}
```

**Purpose:** Show appropriate success message and clear redemption state after successful verification.

---

#### 5. **Updated `showNativeCodeRedemptionSheet()`** (Lines 895-936)

**Critical Changes:**

```dart
// 🎟️ CRITICAL: Set flag BEFORE showing sheet so purchase listener can detect offer code redemptions
_isRedeemingOfferCode = true;
_offerCodeRedemptionStartedAt = DateTime.now();
print('🎟️ [PurchaseService] Offer code redemption flow started - flag set to true');

// Ensure purchase listener is active
startListeningPurchases();

// ... show native sheet ...

if (!success) {
  // Clear flag if sheet failed to show
  _isRedeemingOfferCode = false;
  _offerCodeRedemptionStartedAt = null;
} else {
  // Start timeout to reset flag after 5 minutes (safety mechanism)
  Future.delayed(const Duration(minutes: 5), () {
    if (_isRedeemingOfferCode) {
      print('⏰ [PurchaseService] Offer code redemption timeout - clearing flag');
      _isRedeemingOfferCode = false;
      _offerCodeRedemptionStartedAt = null;
    }
  });
}
```

**Purpose:** 
- Set flag **before** showing redemption sheet
- Ensure purchase listener is active
- Implement 5-minute timeout safety mechanism
- Clear flag if sheet fails to show

---

#### 6. **Updated `clearPromoOffer()`** (Lines 887-893)

```dart
void clearPromoOffer() {
  promoOfferActive.value = false;
  _activePromoCode = null;
  _isRedeemingOfferCode = false;
  _offerCodeRedemptionStartedAt = null;
  print('🎟️ Promotional offer state and offer code redemption state cleared');
}
```

**Purpose:** Reset all promo and offer code state on app launch (prevents stale state).

---

## 🔄 NEW FLOW

```
User Action: Tap "Redeem a Code" button
    ↓
showNativeCodeRedemptionSheet()
    ↓
✅ Set _isRedeemingOfferCode = true
✅ Set _offerCodeRedemptionStartedAt = now
✅ Ensure purchase listener is active
    ↓
Apple's native redemption sheet appears
    ↓
User enters code → Taps "Redeem Offer"
    ↓
Apple processes transaction ✅
    ↓
StoreKit sends purchase to purchaseStream
    ↓
✅ Purchase arrives with PurchaseStatus.restored
    ↓
✅ Listener detects: _isRedeemingOfferCode == true
    ↓
✅ Reclassifies as PurchaseStatus.purchased
    ↓
✅ Calls _handleVerifiedPurchase(p)
    ↓
✅ Calls iapVerify Cloud Function
    ↓
✅ Backend validates with Apple
✅ Backend creates/updates Firestore entitlements
✅ Backend stores transaction in iapOwnership
    ↓
✅ EntitlementsService refreshes
    ↓
✅ isPremium.value = true
    ↓
✅ PaywallScreen listener detects premium
    ↓
✅ PaywallScreen auto-dismisses with Navigator.pop()
    ↓
✅ User sees: "🎉 Offer Redeemed! 🎆 Welcome to Premium!"
    ↓
✅ User is now a Premium Member
```

---

## 🛡️ SAFETY MECHANISMS

### 1. **Time-Based Window**
- Redemptions are only recognized within 5 minutes of starting
- Prevents false positives from unrelated events

### 2. **Automatic Timeout**
- Flag automatically resets after 5 minutes
- Prevents stuck state if purchase fails or is canceled

### 3. **State Cleanup**
- Flag is cleared on successful verification
- Flag is cleared if sheet fails to show
- Flag is cleared on app launch (`clearPromoOffer()`)

### 4. **Logging**
- Every step is logged with 🎟️ prefix for easy debugging
- Includes timestamps and correlation IDs

---

## 🧪 TESTING CHECKLIST

Test these scenarios before deploying to production:

- [ ] **New user redeems valid offer code** → Should grant premium immediately
- [ ] **Existing standard user redeems code** → Should upgrade to premium and dismiss paywall
- [ ] **User cancels redemption sheet** → Should return to paywall, no state changes
- [ ] **User enters invalid code** → Should show Apple's error, not crash
- [ ] **User closes app mid-redemption** → Should grant premium on next launch if Apple processed it
- [ ] **User taps "Restore Purchases"** → Should still work independently
- [ ] **User makes normal purchase** → Should not be affected by offer code logic
- [ ] **Multiple redemption attempts** → Should handle gracefully, not duplicate grants

---

## 📊 MONITORING

After deployment, monitor these metrics in Firebase Console:

### Firebase Functions Logs
- Search for: `🎟️ Offer code redemption`
- Watch for: `iapVerify` success rate (should be 95%+)
- Check for: Any new error patterns

### Firebase Analytics
- Event: `offer_code_redeemed`
- Track: Conversion rate from redemption to premium grant

### Firestore
- Collection: `iapOwnership`
- Check: `isPromoTransaction` field is being set correctly

---

## 🚀 BACKEND (No Changes Needed)

The backend already handles everything correctly:

✅ `iapVerify` validates all Apple receipts  
✅ Detects promotional transactions via `offerIdentifier`  
✅ Stores `isPromoTransaction` flag in Firestore  
✅ Creates/updates entitlements atomically  
✅ Records transactions in `iapOwnership` collection  
✅ Handles `OFFER_REDEEMED` webhook events  

The fix was **100% frontend** - we just needed to route offer code redemptions through the existing verification flow.

---

## 💡 KEY INSIGHTS

1. **Apple's StoreKit is quirky:** Offer codes send `restored` status, not `purchased`
2. **State management is critical:** Must track user intent (restore vs. redeem vs. purchase)
3. **iOS best practice:** Always have purchase observer active before showing ANY IAP UI
4. **Safety first:** Implement timeouts and state cleanup to prevent edge cases
5. **Backend was solid:** The existing verification flow worked perfectly once we routed purchases correctly

---

## 📝 FILES CHANGED

- ✅ `lib/core/services/purchase_service.dart` - All changes

**Total Lines Changed:** ~60 lines  
**New Code:** ~40 lines  
**Modified Code:** ~20 lines  

---

## ✅ DEPLOYMENT READINESS

- [x] Code changes complete
- [x] Linting errors: None
- [x] Compilation: Successful
- [x] Backend changes: None required
- [ ] Testing: Ready for TestFlight beta
- [ ] Documentation: Complete (this file)

**Next Steps:**
1. Test in TestFlight with a test offer code
2. Monitor logs for 24-48 hours
3. Deploy to production if no issues found

---

**Fix implemented by:** AI Assistant  
**Reviewed by:** Senior Developer (You)  
**Status:** ✅ Complete - Ready for Testing

