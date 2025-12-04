import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'entitlements_service.dart';
import '../../widgets/top_banner.dart';
import 'apple_offer_code_service.dart';

/// Minimal purchase scaffolding for product discovery (no purchase flow yet).
class PurchaseService {
  PurchaseService._internal();
  static final PurchaseService instance = PurchaseService._internal();

  // Support multiple iOS monthly subscription product IDs
  static const List<String> iosMonthlyIds = [
    
    'premium_monthly_pr0',
    'premium_monthly',
    'premium_monthly_pro',
    'premium_monthly_pro2',
  ];
  static const String androidMonthlyId = 'premium_monthly';
  
  // Map promo codes to their specific product IDs
  // This ensures the correct product is selected when a promo is active
  static const Map<String, String> promoToProductMap = {
    'GOLDENYEAR': 'premium_monthly_pr0',
    'MOMENTUM2025': 'premium_monthly',      // Weekly subscription ($5.99/week)
    'LIMITLESS2025': 'premium_monthly',     // Weekly subscription ($5.99/week)
        // Monthly subscription ($5.99/month)
  };
  
  // Reverse map for checking which promo a product supports
  // Note: premium_monthly supports multiple promo codes
  static const Map<String, String> productToPromoMap = {
    'premium_monthly_pr0': 'GOLDENYEAR',
    'premium_monthly': 'MOMENTUM2025',      // Default promo for weekly (LIMITLESS2025 also works)
    
  };
  
  // Helper method to get the primary iOS monthly ID (first in list)
  static String get iosMonthlyId => iosMonthlyIds.first;
  
  // Helper method to get all supported iOS monthly IDs
  static List<String> get supportedIosMonthlyIds => iosMonthlyIds;
  
  // Helper method to check if a product ID is a supported iOS monthly subscription
  static bool isSupportedIosMonthlyId(String productId) => iosMonthlyIds.contains(productId);

  final ValueNotifier<bool> storeAvailable = ValueNotifier<bool>(false);
  final ValueNotifier<ProductDetails?> premiumProductMonthly = ValueNotifier<ProductDetails?>(null);
  final ValueNotifier<List<String>> notFoundIds = ValueNotifier<List<String>>(<String>[]);
  final ValueNotifier<String?> infoMessage = ValueNotifier<String?>(null);
  final ValueNotifier<bool> promoOfferActive = ValueNotifier<bool>(false);
  // final ValueNotifier<bool> isProcessingPurchase = ValueNotifier<bool>(false);
  String? _activePromoCode;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  DateTime? _lastPurchaseAttempt;

  // Track if we're in a restore operation
  bool _isRestoring = false;
  // Track whether we're waiting for the App Store sheet to appear
  bool _awaitingAppStoreSheet = false;
  // Track when a purchase was initiated so we can classify unexpected "restored" events
  DateTime? _lastPurchaseInitiatedAt;
  // Track if we're in an offer code redemption flow (Apple native redemption sheet)
  bool _isRedeemingOfferCode = false;
  DateTime? _offerCodeRedemptionStartedAt;
  static const String _pendingOfferPrefKey = 'pending_offer_redemption_active';
  static const String _pendingOfferTimestampKey = 'pending_offer_redemption_started_at';

  bool _recentPurchaseInitiated() {
    if (_lastPurchaseInitiatedAt == null) return false;
    final diff = DateTime.now().difference(_lastPurchaseInitiatedAt!);
    return diff.inMinutes < 5; // treat events within 5 minutes as part of the current flow
  }

  bool _recentOfferCodeRedemptionStarted() {
    if (_offerCodeRedemptionStartedAt == null) return false;
    final diff = DateTime.now().difference(_offerCodeRedemptionStartedAt!);
    return diff.inMinutes < 5; // treat events within 5 minutes as part of the redemption flow
  }

  Future<void> _persistOfferRedemptionState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingOfferPrefKey, true);
      await prefs.setInt(_pendingOfferTimestampKey, DateTime.now().millisecondsSinceEpoch);
      print('🎟️ Persisted pending offer redemption flag for crash-safe recovery');
    } catch (e) {
      print('⚠️ Failed to persist pending offer redemption flag: $e');
    }
  }

  Future<void> _clearPersistedOfferRedemptionState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_pendingOfferPrefKey);
      await prefs.remove(_pendingOfferTimestampKey);
      print('🎟️ Cleared pending offer redemption flag');
    } catch (e) {
      print('⚠️ Failed to clear pending offer redemption flag: $e');
    }
  }

  Future<void> restorePendingOfferRedemptionIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getBool(_pendingOfferPrefKey) ?? false;
      if (!pending) {
        print('🎟️ No pending offer redemption detected on startup');
        return;
      }

      final storedTs = prefs.getInt(_pendingOfferTimestampKey);
      _offerCodeRedemptionStartedAt = storedTs != null
          ? DateTime.fromMillisecondsSinceEpoch(storedTs)
          : DateTime.now();
      _isRedeemingOfferCode = true;

      print('🎟️ Pending offer redemption detected on startup - forcing restorePurchases to flush queue');
      await InAppPurchase.instance.restorePurchases();
    } catch (e) {
      print('⚠️ Failed to restore pending offer redemption state: $e');
    }
  }

  Future<PurchaseVerificationData?> _refreshAppleReceiptData() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      print('🧾 Receipt refresh skipped (platform: $defaultTargetPlatform, kIsWeb: $kIsWeb)');
      return null;
    }
    try {
      infoMessage.value ??= 'Refreshing App Store receipt…';
      final addition = InAppPurchase.instance.getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>();
      if (addition == null) {
        print('⚠️ InAppPurchaseStoreKitPlatformAddition not available');
        return null;
      }
      final data = await addition.refreshPurchaseVerificationData();
      if (data == null) {
        print('⚠️ refreshPurchaseVerificationData returned null');
      } else {
        print('🧾 Refreshed App Store receipt length: ${data.serverVerificationData.length}');
      }
      return data;
    } catch (e) {
      print('❌ Failed to refresh App Store receipt: $e');
      return null;
    }
  }

  Future<void> loadProducts() async {
    premiumProductMonthly.value = null;
    notFoundIds.value = <String>[];
    if (kIsWeb) {
      storeAvailable.value = false;
      return;
    }
    final bool available = await InAppPurchase.instance.isAvailable();
    storeAvailable.value = available;
    if (!available) return;

    // IMPORTANT: Do NOT auto-restore on load; this can auto-grant premium without user action
    // Any pending transactions will surface via purchaseStream; we only act on restores when explicitly requested

    final Set<String> ids = {
      if (defaultTargetPlatform == TargetPlatform.iOS) ...iosMonthlyIds else androidMonthlyId,
    };
    try {
      final response = await InAppPurchase.instance.queryProductDetails(ids);
      notFoundIds.value = response.notFoundIDs.toList(growable: false);
      if (response.productDetails.isEmpty) {
        premiumProductMonthly.value = null;
        print('❌ No products found from store');
        return;
      }
      
      print('🔍 Product selection debug:');
      print('  - Active promo: $_activePromoCode');
      print('  - Promo active flag: ${promoOfferActive.value}');
      print('  - Available products: ${response.productDetails.map((p) => p.id).toList()}');
        
      ProductDetails? foundMonthly;
      
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // Check if user has an active promo code that maps to a specific product
        String? targetProductId;
        
        if (_activePromoCode != null && promoToProductMap.containsKey(_activePromoCode)) {
          // User has active promo - prioritize matching product
          targetProductId = promoToProductMap[_activePromoCode];
          print('🎟️ Active promo: $_activePromoCode → Prioritizing product: $targetProductId');
        }
        
        // If we have a target product from promo, try it first
        if (targetProductId != null) {
          try {
            foundMonthly = response.productDetails.firstWhere(
              (p) => p.id == targetProductId,
            );
            print('✅ Selected promo-matched product: ${foundMonthly.id}');
          } catch (e) {
            print('⚠️ Promo product $targetProductId not found, falling back to priority list');
            foundMonthly = null;
          }
        }
        
        // Fallback to priority order if no promo or promo product not found
        if (foundMonthly == null) {
          print('🔄 Using default priority order for product selection');
          for (final productId in iosMonthlyIds) {
            try {
              foundMonthly = response.productDetails.firstWhere(
                (p) => p.id == productId,
              );
              print('📦 Selected product from priority list: ${foundMonthly.id}');
              break;
            } catch (e) {
              // Product not found, continue to next
              continue;
            }
          }
        }
      } else {
        // For Android, use the single monthly ID
        try {
          foundMonthly = response.productDetails.firstWhere(
            (p) => p.id == androidMonthlyId,
          );
          print('📦 Selected Android product: ${foundMonthly.id}');
        } catch (e) {
          print('❌ Android product $androidMonthlyId not found');
        }
      }
      
      premiumProductMonthly.value = foundMonthly;
      
      if (foundMonthly != null) {
        print('📱 Monthly product loaded: ${foundMonthly.id}');
        print('💰 Price: ${foundMonthly.price}');

        if (foundMonthly is ProductDetails) {
  final iosDetails = foundMonthly as ProductDetails;
  print('🔎 iOS product details: ${iosDetails.id} - ${iosDetails.price}');
}

        
        // Log if product matches expected promo
        if (_activePromoCode != null && promoToProductMap.containsKey(_activePromoCode)) {
          final expectedProduct = promoToProductMap[_activePromoCode];
          if (foundMonthly.id == expectedProduct) {
            print('✅ Product matches promo: $_activePromoCode → ${foundMonthly.id}');
          } else {
            print('⚠️ WARNING: Product mismatch! Expected $expectedProduct for promo $_activePromoCode, got ${foundMonthly.id}');
          }
        }
      } else {
        print('❌ No monthly product available');
      }
    } catch (e) {
      print('❌ Failed to load products: $e');
      // Keep UI in a recoverable state
      premiumProductMonthly.value = null;
    }
  }

  void startListeningPurchases() {
    _purchaseSubscription?.cancel();
    _purchaseSubscription = InAppPurchase.instance.purchaseStream.listen((purchases) {
      print('📦 Received ${purchases.length} purchase updates');
      for (final p in purchases) {
        print('📦 Processing purchase: ${p.productID}, status: ${p.status}, transactionDate: ${p.transactionDate}');
        
        // If we recently initiated a buy and receive a restored event, treat it as a purchased flow
        final bool restoredButLikelyNewPurchase =
            !_isRestoring && _recentPurchaseInitiated() && p.status == PurchaseStatus.restored;
        if (restoredButLikelyNewPurchase) {
          print('🧭 Reclassifying restored -> purchased due to recent buy flow');
        }
        
        // 🎟️ OFFER CODE FIX: If we're redeeming an offer code and receive a restored event, treat it as purchased
        final bool offerCodeRedemption =
            _isRedeemingOfferCode && _recentOfferCodeRedemptionStarted() && p.status == PurchaseStatus.restored;
        if (offerCodeRedemption) {
          print('🎟️ Reclassifying restored -> purchased due to offer code redemption flow');
          print('🎟️ Offer code redemption detected - will verify with backend');
        }
        
        final effectiveStatus = (restoredButLikelyNewPurchase || offerCodeRedemption) ? PurchaseStatus.purchased : p.status;
        
        switch (effectiveStatus) {
          case PurchaseStatus.pending:
            print('⏳ Purchase pending: ${p.productID}');
            _awaitingAppStoreSheet = false; // sheet appeared and a transaction is pending now
            infoMessage.value = 'Processing purchase…';
            break;
          case PurchaseStatus.purchased:
            print('✅ Purchase completed: ${p.productID}');
            _handleVerifiedPurchase(p);
            break;
          case PurchaseStatus.restored:
            // Only honor restored events when user explicitly tapped "Restore Purchases"
            if (_isRestoring) {
              print('🔄 Purchase restored (explicit): ${p.productID}');
              _handleVerifiedPurchase(p);
            } else {
              print('🔄 Ignoring auto-restored event (user did not request restore) for ${p.productID}');
              InAppPurchase.instance.completePurchase(p);
              infoMessage.value ??= 'You can restore previous purchases from the Restore button.';
            }
            break;
          case PurchaseStatus.error:
            print('❌ Purchase error: ${p.productID}, error: ${p.error}');
            InAppPurchase.instance.completePurchase(p);
            if (_isRestoring) {
              infoMessage.value = 'No purchases found to restore.';
            } else {
              infoMessage.value = 'Purchase error. Please try again.';
            }
            break;
          case PurchaseStatus.canceled:
            print('🚫 Purchase canceled: ${p.productID}');
            InAppPurchase.instance.completePurchase(p);
            infoMessage.value = 'Purchase canceled.';
            break;
        }
      }
    }, onDone: () {}, onError: (error) {
      print('❌ Purchase stream error: $error');
    });
  }


  Future<void> buyPremiumProduct(ProductDetails product) async {
    // Rate limiting: Only allow one purchase attempt per 3 seconds
    final now = DateTime.now();
    if (_lastPurchaseAttempt != null && 
        now.difference(_lastPurchaseAttempt!).inSeconds < 3) {
      print('🚫 Purchase attempt blocked - too soon after last attempt (${now.difference(_lastPurchaseAttempt!).inSeconds}s ago)');
      return; // Silently ignore duplicate taps
    }
    
    _lastPurchaseAttempt = now;
    print('✅ Purchase attempt allowed - setting rate limit timestamp');
    
    if (product == null) {
      infoMessage.value = 'Product not available. Please try again.';
      return;
    }
    if (EntitlementsService.instance.isPremium.value) {
      infoMessage.value = 'Already Premium.';
      return;
    }
    if (FirebaseAuth.instance.currentUser == null) {
      infoMessage.value = 'Please sign in to purchase.';
      return;
    }
    
    print('🛒 ===== INITIATING PURCHASE =====');
    print('🛒 Product: ${product.id}');
    print('🛒 Price: ${product.price}');
    print('🛒 User: ${FirebaseAuth.instance.currentUser?.uid}');
    print('🛒 Has Promo: ${promoOfferActive.value}');
    print('🛒 Promo Code: $_activePromoCode');
    
    // ✅ CRITICAL: Validate that product matches active promo
    if (promoOfferActive.value && _activePromoCode != null) {
      final expectedProduct = promoToProductMap[_activePromoCode];
      
      if (expectedProduct != null && product.id != expectedProduct) {
        print('❌ ERROR: Promo $_activePromoCode requires $expectedProduct but attempting to buy ${product.id}');
        infoMessage.value = 'Product mismatch detected. Reloading...';
        
        // Attempt to reload correct product
        await loadProducts();
        
        // Check if correct product is now loaded
        if (premiumProductMonthly.value?.id == expectedProduct) {
          print('✅ Correct product reloaded: ${premiumProductMonthly.value!.id}');
          infoMessage.value = 'Please try purchasing again.';
        } else {
          print('❌ Failed to load correct product for promo');
          infoMessage.value = 'Unable to load promotional product. Please try again.';
        }
        return;
      }
      
      print('✅ Product ${product.id} matches promo $_activePromoCode');
    }
    
    // Explicitly set this as NOT a restore operation
    _isRestoring = false; 
    _lastPurchaseInitiatedAt = DateTime.now();
    
    try {
      // Create deterministic UUID from user ID for appAccountToken (StoreKit 2)
      // This allows Apple to link the purchase to this specific user account
      // enabling "self-healing" transactions even if our backend misses the webhook.
      final userUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      String? appAccountToken;
      
      if (userUid.isNotEmpty) {
        try {
          // Generate a v5 UUID based on the user ID to ensure it's a valid UUID format
          // consistent for this user.
          appAccountToken = const Uuid().v5(Uuid.NAMESPACE_URL, userUid);
          print('🔐 Generated appAccountToken for user $userUid: $appAccountToken');
        } catch (e) {
          print('⚠️ Failed to generate appAccountToken: $e');
        }
      }

      // Create purchase parameter
      PurchaseParam purchaseParam = PurchaseParam(
        productDetails: product,
        applicationUserName: appAccountToken,
      );
      
      // For promotional offers, Apple handles the discount automatically
      // when the user has an active promotional offer in their account
      // No special parameters needed - the discount is applied server-side by Apple
      
      if (promoOfferActive.value) {
        infoMessage.value = 'Processing promotional subscription...';
        print('🎟️ Starting promotional purchase with code: $_activePromoCode');
      } else {
        infoMessage.value = 'Starting purchase...';
        print('🛒 Starting regular purchase');
      }
      
      print('🛒 Calling buyNonConsumable...');
      final success = await InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);
      
      print('🛒 buyNonConsumable returned: $success');
      
      if (!success) {
        _isRestoring = false; // Reset flag
        infoMessage.value = 'Failed to start purchase. Please try again.';
        print('❌ buyNonConsumable returned false');
      } else {
        print('✅ Purchase request sent to App Store');
        // Wait briefly for a pending event; if none, show troubleshooting help
        _awaitingAppStoreSheet = true;
        Future.delayed(const Duration(seconds: 6), () {
          if (_awaitingAppStoreSheet) {
            final message = promoOfferActive.value 
              ? 'If you don\'t see Apple\'s purchase dialog: ensure your promotional code is valid and you\'re signed into the correct App Store account.'
              : 'If you don\'t see Apple\'s purchase dialog: ensure you\'re signed into a Sandbox account in Settings → App Store, In‑App Purchases are allowed, and try again.';
            infoMessage.value = message;
          }
        });
      }
    } catch (e) {
      print('❌ Purchase error: $e');
      _isRestoring = false; // Reset flag
      infoMessage.value = 'Purchase failed. Please try again.';
    }
  }

  Future<void> restorePurchases() async {
    if (FirebaseAuth.instance.currentUser == null) {
      infoMessage.value = 'Please sign in to restore purchases.';
      return;
    } 
  

    _isRestoring = true;
    infoMessage.value = 'Restoring purchases…';
    
    try {
      await InAppPurchase.instance.restorePurchases();
      
      // Wait a bit to see if any purchases come through the stream
      await Future.delayed(const Duration(seconds: 3));
      
      // If we're still restoring after the delay, it means no purchases were found
      if (_isRestoring) {
        _isRestoring = false;
        infoMessage.value = 'No previous purchases found.';
      }
    } catch (e) {
      _isRestoring = false;
      infoMessage.value = 'Error restoring purchases. Please try again.';
    }
  }

  Future<void> redeemCode() async {
    // This method is deprecated. Use showPromoCodeDialog() instead.
    infoMessage.value = 'Use the "Enter Promo Code" button to redeem promotional offers.';
    print('🎫 Promo code redemption requested - use showPromoCodeDialog() instead');
  }

  /// Shows custom promo code input dialog
  /// @deprecated This is the legacy custom promo code system.
  /// Use Apple's native offer codes via showNativeCodeRedemptionSheet() instead.
  /// This method is kept functional during migration period only.
  @Deprecated('Use Apple native offer codes via showNativeCodeRedemptionSheet()')
  Future<void> showPromoCodeDialog(BuildContext context) async {
    String promoCode = '';
    
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Enter Promo Code'),
          content: TextField(
            onChanged: (value) => promoCode = value,
            decoration: const InputDecoration(
              hintText: 'Enter your promotional code',
              labelText: 'Promo Code',
            ),
            textCapitalization: TextCapitalization.characters,
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                if (promoCode.trim().isNotEmpty) {
                  _processPromoCode(promoCode.trim(), context);
                }
              },
              child: const Text('Apply Code'),
            ),
          ],
        );
      },
    );
  }

  // Prevent multiple simultaneous promo submissions
  bool _isProcessingPromo = false;

  /// Process the entered promo code
  /// @deprecated Part of legacy custom promo system. Kept functional during migration.
  /// New implementations should use Apple's native offer codes via App Store Connect.
  @Deprecated('Part of legacy promo system - migrate to Apple native offer codes')
  Future<void> _processPromoCode(String code, BuildContext context) async {
    if (_isProcessingPromo) {
      return; // Ignore re-entries while processing
    }
    _isProcessingPromo = true;
    infoMessage.value = 'Validating promo code...';
    
    try {
      // Validate with backend to check eligibility
      final result = await _validatePromoCodeWithBackend(code);
      
      if (result['success'] == true) {
        // Set promo as active - discount will be applied during normal purchase
        _activePromoCode = code;
        promoOfferActive.value = true;
        
        // ✅ CRITICAL: Reload products to get the correct one for this promo
        print('🔄 Reloading products for promo: $code');
        await loadProducts();
        
        // Verify we loaded the correct product
        if (premiumProductMonthly.value != null) {
          final expectedProduct = promoToProductMap[code];
          final loadedProduct = premiumProductMonthly.value!.id;
          
          if (loadedProduct == expectedProduct) {
            print('✅ Correct product loaded for promo: $loadedProduct');
          } else {
            print('⚠️ WARNING: Expected $expectedProduct for promo $code, but loaded $loadedProduct');
          }
        } else {
          print('❌ ERROR: No product loaded after promo validation');
        }
        
        HapticFeedback.mediumImpact();
        infoMessage.value = 'Promo code applied! Your first year will be free.';
        
        // Show success dialog with clear next steps
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text('Promo Applied!'),
              ],
            ),
            content: const Text(
              'Your promotional code is active. When you subscribe, you\'ll get your first 12 months free!'
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
      } else {
        // Validation failed – show error only
        HapticFeedback.lightImpact();
        await _showPromoCodeErrorDialog(context, result['message'] ?? 'Invalid promo code. Please try again.');
        infoMessage.value = 'Promo code validation failed.';
      }
      
    } catch (e) {
      print('❌ Error processing promo code: $e');
      HapticFeedback.lightImpact();
      await _showPromoCodeErrorDialog(context, 'Network error. Please try again.');
      infoMessage.value = 'Error processing promo code. Please try again.';
    } finally {
      _isProcessingPromo = false;
    }
  }

  /// Validate promo code with backend
  /// @deprecated Part of legacy custom promo system. Kept functional during migration.
  /// Apple's native offer codes handle validation automatically via App Store.
  @Deprecated('Part of legacy promo system - Apple handles validation for native offer codes')
  Future<Map<String, dynamic>> _validatePromoCodeWithBackend(String code) async {
    try {
      // Generate correlation ID for tracking
      final correlationId = 'promo_${DateTime.now().millisecondsSinceEpoch}_${code.hashCode.abs()}';
      print('🎟️ Validating promo with correlationId: $correlationId');
      
      final callable = FirebaseFunctions.instance.httpsCallable('validatePromoCode');
      final result = await callable.call({
        'code': code,
        'userId': FirebaseAuth.instance.currentUser?.uid,
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        'correlationId': correlationId,
      });
      
      return Map<String, dynamic>.from(result.data as Map);
    } catch (e) {
      print('❌ Backend validation error: $e');
      return {
        'success': false,
        'message': 'Network error. Please check your connection and try again.'
      };
    }
  }

  // REMOVED: _applyPromoCodeEntitlements()
  // Client-side premium granting is removed. Apple promotional offers
  // handle premium granting automatically through the normal purchase flow.
  // Entitlements are granted by the backend after successful promotional purchase.

  /// Show success dialog for promo code redemption
  Future<void> _showPromoCodeSuccessDialog(BuildContext context) async {
    // Use a small delay to ensure the previous dialog is fully closed
    await Future.delayed(const Duration(milliseconds: 100));
    
    if (!context.mounted) return; // Check if context is still valid
    
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Promo Code Applied!',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Congratulations! Your promo code has been successfully applied.'),
                SizedBox(height: 16),
                Text(
                  'You now have access to all Premium features for 12 months!',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
  }

  /// Show error dialog for promo code redemption
  Future<void> _showPromoCodeErrorDialog(BuildContext context, String message) async {
    // Use a small delay to ensure the previous dialog is fully closed
    await Future.delayed(const Duration(milliseconds: 100));
    
    if (!context.mounted) return; // Check if context is still valid
    
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error, color: Colors.red, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Promo Code Error',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(child: Text(message)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Try Again'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleVerifiedPurchase(PurchaseDetails p) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      print('❌ No signed-in user for purchase verification');
      InAppPurchase.instance.completePurchase(p);
      return;
    }

    print('🔍 Verifying purchase for user: ${currentUser.uid}');
    print('🔍 Purchase details: ${p.productID}, status: ${p.status}');
    print('🧾 purchaseID: ${p.purchaseID ?? 'unknown'}, pendingCompletePurchase: ${p.pendingCompletePurchase}');
    print('🧾 transactionDate: ${p.transactionDate}, localReceiptLen: ${p.verificationData.localVerificationData.length}, serverReceiptLen: ${p.verificationData.serverVerificationData.length}');
    
    // Determine if this is actually a restore or new purchase
    final bool isRestoredStatus = p.status == PurchaseStatus.restored;
    final bool restoredButLikelyNewPurchase = !_isRestoring && _recentPurchaseInitiated() && isRestoredStatus;
    final bool offerCodeRedemption = _isRedeemingOfferCode && _recentOfferCodeRedemptionStarted() && isRestoredStatus;
    final bool isActualRestore = (isRestoredStatus && !restoredButLikelyNewPurchase && !offerCodeRedemption) || _isRestoring;
    print('🔍 Purchase classification - Status: ${p.status}, _isRestoring: $_isRestoring, _isRedeemingOfferCode: $_isRedeemingOfferCode, recentPurchaseInitiated: ${_recentPurchaseInitiated()}, recentOfferCodeRedemption: ${_recentOfferCodeRedemptionStarted()}, Reclassified restore: $restoredButLikelyNewPurchase, Offer code redemption: $offerCodeRedemption, Treating as restore: $isActualRestore');

    try {
      // Generate correlation ID for tracking
      final correlationId = 'purchase_${DateTime.now().millisecondsSinceEpoch}_${p.productID.hashCode.abs()}';
      print('🔍 Verifying purchase with correlationId: $correlationId');

      final callable = FirebaseFunctions.instance.httpsCallable('iapVerify');
      final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
      String activeReceipt = _extractReceiptForBackend(p, platform);
      bool verificationSuccess = false;
      String failureMessage = '';
      bool retriedWithFreshReceipt = false;
      int attemptCount = 0;

      infoMessage.value ??= 'Verifying purchase…';

      while (true) {
        attemptCount++;
      print('🧾 Sending receipt for verification (attempt $attemptCount, refreshed: $retriedWithFreshReceipt)');
      print('🧾 Receipt type: ${activeReceipt.contains('.') ? 'JWS (StoreKit 2)' : 'AppStore Receipt Blob'}');
      final result = await callable.call({
          'receipt': activeReceipt,
          'platform': platform,
          'productId': p.productID,
          'isRestore': isActualRestore,
          'correlationId': correlationId,
          'attempt': attemptCount,
          'usedRefreshedReceipt': retriedWithFreshReceipt,
        });

        final data = (result.data is Map)
            ? Map<String, dynamic>.from(result.data as Map)
            : <String, dynamic>{};
        verificationSuccess = data['success'] == true;
        failureMessage = (data['message'] ?? '').toString();

        if (verificationSuccess) {
          break;
        }

        final bool canRetryWithFreshReceipt =
            !retriedWithFreshReceipt && platform == 'ios';
        if (canRetryWithFreshReceipt) {
          print('⚠️ Verification failed ($failureMessage). Attempting to refresh App Store receipt...');
          final refreshedData = await _refreshAppleReceiptData();
          if (refreshedData != null) {
            retriedWithFreshReceipt = true;
            activeReceipt = refreshedData.serverVerificationData;
            continue;
          } else {
            print('⚠️ Receipt refresh returned null - cannot retry');
          }
        }

        break;
      }

      if (verificationSuccess) {
        print('✅ Purchase verification successful, clearing debug override and updating entitlements');
        
        // Ensure any local override is cleared; rely on Firestore entitlement flip
        await EntitlementsService.instance.clearDebugOverride();
        
        // 🚀 OPTIMISTIC UPDATE: Grant access immediately!
        EntitlementsService.instance.enableOptimisticPremium();
        
        print('✅ Debug override cleared, waiting for Firestore propagation...');
        
        // Add small delay to allow Firestore write propagation
        // Reduced from 1500ms since we have optimistic update now
        await Future.delayed(const Duration(milliseconds: 500));
        
        // Force a refresh of the entitlements to ensure UI updates immediately
        await EntitlementsService.instance.refreshEntitlements();
        
        print('🔍 Entitlements refreshed with correlationId: $correlationId');
        
        // Check if this was a promotional purchase or offer code redemption
        final wasPromoTransaction = promoOfferActive.value && _activePromoCode != null;
        final wasOfferCodeRedemption = _isRedeemingOfferCode;
        
        if (_isRestoring) {
          infoMessage.value = 'Restore completed. Premium active.';
          TopBanner.showSuccess('Restore completed');
        } else if (wasOfferCodeRedemption) {
          // Special handling for offer code redemptions (Apple native)
          infoMessage.value = 'Offer code redeemed! Premium unlocked.';
          TopBanner.showSuccess('🎉 Offer Redeemed!');
          TopBanner.showSuccess('🎆 Welcome to Premium!');
          
          print('🎟️ Offer code redemption completed successfully');
          
          // Clear the offer code state
          _isRedeemingOfferCode = false;
          _offerCodeRedemptionStartedAt = null;
          await _clearPersistedOfferRedemptionState();
        } else if (wasPromoTransaction) {
          // Special handling for promotional purchases (legacy custom promo system)
          infoMessage.value = 'Promotional offer redeemed! 12 months of Premium unlocked.';
          TopBanner.showSuccess('🎉 Promo Code Redeemed!');
          TopBanner.showSuccess('🎆 Welcome to 12 months of Premium!');
          
          // Clear the promo state after successful redemption
          promoOfferActive.value = false;
          _activePromoCode = null;
          
          print('🎟️ Promotional purchase completed successfully');
        } else {
          infoMessage.value = 'Purchase successful. Premium unlocked.';
          TopBanner.showSuccess('Premium unlocked');
          
          // Show a more prominent success message
          TopBanner.showSuccess('🎉 Welcome to Premium! Your features are now unlocked.');
        }
        _isRestoring = false;
        
        // Log the current premium status for debugging
        print('🔍 Current premium status after purchase: ${EntitlementsService.instance.isPremium.value}');
        print('🔍 Was promotional transaction: $wasPromoTransaction');
      } else {
        // Map server messages to user-friendly text
        print('❌ Purchase verification failed after $attemptCount attempts. Message: $failureMessage');
        switch (failureMessage) {
          case 'owned_by_different_user':
            infoMessage.value = 'This purchase belongs to a different account.';
            break;
          case 'unbound_purchase':
            infoMessage.value = 'No previous purchases found for this account.';
            break;
          case 'verification failed':
            infoMessage.value = 'Store could not verify this purchase.';
            break;
          default:
            infoMessage.value = _isRestoring
                ? 'No valid purchases found to restore.'
                : 'Purchase verification failed. Please tap Restore Purchases or contact support.';
        }

        if (offerCodeRedemption) {
          print('🎟️ Offer code verification failed - triggering restorePurchases() for ${currentUser.uid}');
          try {
            _isRestoring = true;
            await InAppPurchase.instance.restorePurchases();
          } catch (restoreError) {
            print('⚠️ Failed to trigger restorePurchases after offer code failure: $restoreError');
          }
        }
      }
      
      // Only complete purchase if successful or if it's a non-retriable error
      // If it's a network error or verification failed but might succeed later, don't complete
      // so it stays in the queue and retries on next app launch.
      if (verificationSuccess || 
          failureMessage == 'owned_by_different_user' || 
          failureMessage == 'unbound_purchase' || // Can't verify without binding
          failureMessage.contains('verification failed')) { // Hard failure
        print('✅ Completing purchase transaction ${p.productID}');
        await InAppPurchase.instance.completePurchase(p);
      } else {
        print('⚠️ NOT completing purchase transaction ${p.productID} - will retry verification later');
      }

    } catch (e) {
      print('❌ Exception during purchase handling: $e');
      if (_isRestoring) {
        infoMessage.value = 'Error verifying restored purchases.';
      } else {
        infoMessage.value = 'Purchase verification failed. Please try again.';
      }
      // Do NOT complete purchase on exception (likely network), so it retries
    }
  }

  /// Extracts the correct receipt data per platform for backend verification.
  /// iOS: Get the full App Store receipt bundle, not individual transaction data
  /// Android: ensure we send the purchaseToken; parse JSON if needed.
  String _extractReceiptForBackend(PurchaseDetails p, String platform) {
    if (platform == 'ios') {
      // For iOS, both localVerificationData and serverVerificationData contain transaction data
      // We need to get the actual App Store receipt bundle using SKReceiptRefreshRequest
      // Since we can't easily access that here, let's try serverVerificationData first
      // and indicate to the server it needs to be handled differently
      
      final localData = p.verificationData.localVerificationData;
      final serverData = p.verificationData.serverVerificationData;
      
      print('iOS receipt data:');
      print('- localVerificationData length: ${localData.length}');
      print('- serverVerificationData length: ${serverData.length}');
      
      // Check data types
      final localIsJWT = _isJWT(localData);
      final serverIsJWT = _isJWT(serverData);
      final localIsTransactionJson = _isBase64EncodedJson(localData);
      final serverIsTransactionJson = _isBase64EncodedJson(serverData);
      
      print('- localData is JWT: $localIsJWT');
      print('- serverData is JWT: $serverIsJWT');
      print('- localData is transaction JSON: $localIsTransactionJson');
      print('- serverData is transaction JSON: $serverIsTransactionJson');
      
      // Prefer JWT (StoreKit 2) over transaction JSON
      if (serverIsJWT && serverData.isNotEmpty) {
        print('Using serverVerificationData (StoreKit 2 JWT)');
        return serverData;
      } else if (localIsJWT && localData.isNotEmpty) {
        print('Using localVerificationData (StoreKit 2 JWT)');
        return localData;
      } else if (!serverIsTransactionJson && serverData.isNotEmpty) {
        print('Using serverVerificationData (not transaction JSON)');
        return serverData;
      } else if (!localIsTransactionJson && localData.isNotEmpty) {
        print('Using localVerificationData (not transaction JSON)');
        return localData;
      } else {
        // Both are transaction JSON - server can handle this
        print('Using serverVerificationData (will be processed as transaction data)');
        return serverData;
      }
    }

    // Android: serverVerificationData should be the purchaseToken.
    final data = p.verificationData.serverVerificationData;
    try {
      if (data.trim().startsWith('{')) {
        final decoded = jsonDecode(data) as Map<String, dynamic>;
        final token = decoded['purchaseToken'] ?? decoded['token'];
        if (token is String && token.isNotEmpty) return token;
      }
    } catch (_) {}

    return data;
  }
  
  /// Check if a base64 string contains JSON data (indicating it's transaction data, not a receipt)
  bool _isBase64EncodedJson(String data) {
    if (!_isBase64(data)) return false;
    
    try {
      final decoded = utf8.decode(base64Decode(data));
      return decoded.trim().startsWith('{');
    } catch (_) {
      return false;
    }
  }
  
  /// Check if a string is a JWT (contains 3 parts separated by dots)
  bool _isJWT(String str) {
    return str.trim().split('.').length == 3;
  }
  
  /// Check if a string is valid base64
  bool _isBase64(String str) {
    final base64Regex = RegExp(r'^[A-Za-z0-9+/]*={0,2}$');
    return base64Regex.hasMatch(str.trim());
  }

  // /// Sets purchase processing state and starts 5-second cooldown
  // Future<void> _startPurchaseProcessing() async {
  //   isProcessingPurchase.value = true;
  //   await Future.delayed(const Duration(seconds: 5));
  //   isProcessingPurchase.value = false;
  // }

  // REMOVED: presentAppleRedemptionSheetIfAvailable()
  // This method was for gift cards, not promotional offers.
  // Promotional offers work automatically during normal purchase flow.
  
  /// Clear promotional offer state and offer code redemption state
  Future<void> clearPromoOffer() async {
    promoOfferActive.value = false;
    _activePromoCode = null;
    _isRedeemingOfferCode = false;
    _offerCodeRedemptionStartedAt = null;
    await _clearPersistedOfferRedemptionState();
    print('🎟️ Promotional offer state and offer code redemption state cleared');
  }
  
  /// Get current promotional code
  String? get activePromoCode => _activePromoCode;
  
  /// Check if promotional offer is active
  bool get hasActivePromo => promoOfferActive.value && _activePromoCode != null;

  /// Show native code redemption sheet (iOS 14+) or fallback to custom dialog
  /// This method checks the feature flag and uses Apple's native sheet when enabled.
  /// Falls back to legacy custom dialog if feature flag is disabled or platform unsupported.
  Future<void> showNativeCodeRedemptionSheet(BuildContext context) async {
    print('🎟️ [PurchaseService] Showing code redemption interface...');
    
    // 🎟️ CRITICAL: Set flag BEFORE showing sheet so purchase listener can detect offer code redemptions
    _isRedeemingOfferCode = true;
    _offerCodeRedemptionStartedAt = DateTime.now();
    await _persistOfferRedemptionState();
    print('🎟️ [PurchaseService] Offer code redemption flow started - flag set to true');
    
    // Ensure purchase listener is active
    startListeningPurchases();
    
    // Check if we should use native sheet (feature flag + platform check)
    final shouldUseNative = await AppleOfferCodeService.instance.shouldUseNativeSheet();
    
    if (shouldUseNative) {
      print('✅ [PurchaseService] Using Apple native redemption sheet');
      final success = await AppleOfferCodeService.instance.presentNativeRedemptionSheet(context);
      
      if (!success) {
        print('⚠️ [PurchaseService] Native sheet failed, falling back to custom dialog');
        // Clear flag if sheet failed to show
        _isRedeemingOfferCode = false;
        _offerCodeRedemptionStartedAt = null;
        await _clearPersistedOfferRedemptionState();
        // Fallback to custom dialog if native fails
        // ignore: deprecated_member_use_from_same_package
        await showPromoCodeDialog(context);
      } else {
        print('✅ [PurchaseService] Native sheet completed - waiting for purchase update...');
        // Start timeout to reset flag after 5 minutes (safety mechanism)
        Future.delayed(const Duration(minutes: 5), () {
          if (_isRedeemingOfferCode) {
            print('⏰ [PurchaseService] Offer code redemption timeout - clearing flag');
            _isRedeemingOfferCode = false;
            _offerCodeRedemptionStartedAt = null;
            _clearPersistedOfferRedemptionState();
          }
        });
      }
    } else {
      print('ℹ️ [PurchaseService] Using legacy custom promo dialog (feature flag disabled or unsupported platform)');
      // Clear flag for legacy flow (handles its own state)
      _isRedeemingOfferCode = false;
      _offerCodeRedemptionStartedAt = null;
      await _clearPersistedOfferRedemptionState();
      // Use legacy custom dialog
      // ignore: deprecated_member_use_from_same_package
      await showPromoCodeDialog(context);
    }
  }

  void dispose() {
    _purchaseSubscription?.cancel();
  }
}
