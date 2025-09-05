import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'entitlements_service.dart';
import '../navigation.dart';
import '../../widgets/top_banner.dart';

/// Minimal purchase scaffolding for product discovery (no purchase flow yet).
class PurchaseService {
  PurchaseService._internal();
  static final PurchaseService instance = PurchaseService._internal();

  static const String iosPremiumId = 'com.prosperpro.premium_unlock';
  static const String androidPremiumId = 'premium_unlock';
  static const String iosMonthlyId = 'com.prosperpro.premium_monthly';
  static const String androidMonthlyId = 'premium_monthly';

  final ValueNotifier<bool> storeAvailable = ValueNotifier<bool>(false);
  // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
  // final ValueNotifier<ProductDetails?> premiumProductLifetime = ValueNotifier<ProductDetails?>(null);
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

  bool _recentPurchaseInitiated() {
    if (_lastPurchaseInitiatedAt == null) return false;
    final diff = DateTime.now().difference(_lastPurchaseInitiatedAt!);
    return diff.inMinutes < 5; // treat events within 5 minutes as part of the current flow
  }

  Future<void> loadProducts() async {
    // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
    // premiumProductLifetime.value = null;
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
      defaultTargetPlatform == TargetPlatform.iOS ? iosPremiumId : androidPremiumId,
      defaultTargetPlatform == TargetPlatform.iOS ? iosMonthlyId : androidMonthlyId,
    };
    try {
      final response = await InAppPurchase.instance.queryProductDetails(ids);
      notFoundIds.value = response.notFoundIDs.toList(growable: false);
      if (response.productDetails.isEmpty) {
        // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
        // premiumProductLifetime.value = null;
        premiumProductMonthly.value = null;
        return;
      }
        
      // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
      // ProductDetails? foundLifetime;
      ProductDetails? foundMonthly;
      // final lifetimeId = defaultTargetPlatform == TargetPlatform.iOS ? iosPremiumId : androidPremiumId;
      final monthlyId = defaultTargetPlatform == TargetPlatform.iOS ? iosMonthlyId : androidMonthlyId;

      for (final p in response.productDetails) {
        // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
        // if (p.id == lifetimeId) {
        //   foundLifetime = p;
        // } else 
        if (p.id == monthlyId) {
          foundMonthly = p;
        }
      }
      // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
      // premiumProductLifetime.value = foundLifetime;
      premiumProductMonthly.value = foundMonthly;
        
      // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
      // print('📱 Lifetime product: ${premiumProductLifetime.value?.id}, price: ${premiumProductLifetime.value?.price}');
      print('📱 Monthly product: ${premiumProductMonthly.value?.id}, price: ${premiumProductMonthly.value?.price}');
    } catch (e) {
      print('❌ Failed to load products: $e');
      // Keep UI in a recoverable state
      // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
      // premiumProductLifetime.value = null;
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
        
        final effectiveStatus = restoredButLikelyNewPurchase ? PurchaseStatus.purchased : p.status;
        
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

  // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
  // Future<void> buyPremium() async {
  //   final product = premiumProductLifetime.value;
  //   if (product == null) {
  //     infoMessage.value = 'Product not available. Please try again.';
  //     return;
  //   }
  //   if (EntitlementsService.instance.isPremium.value) {
  //     infoMessage.value = 'Already Premium.';
  //     return;
  //   }
  //   if (FirebaseAuth.instance.currentUser == null) {
  //     infoMessage.value = 'Please sign in to purchase.';
  //     return;
  //   }
  //   
  //   print('🛒 ===== INITIATING NEW PURCHASE =====');
  //   print('🛒 Product: ${product.id}');
  //   print('🛒 Price: ${product.price}');
  //   print('🛒 User: ${FirebaseAuth.instance.currentUser?.uid}');
  //   
  //   // Explicitly set this as NOT a restore operation
  //   _isRestoring = false; 
  //   _lastPurchaseInitiatedAt = DateTime.now();
  //   infoMessage.value = 'Starting purchase...';
  //   
  //   try {
  //     // Create purchase parameter
  //     final purchaseParam = PurchaseParam(productDetails: product);
  //     
  //     print('🛒 Calling buyNonConsumable...');
  //     final success = await InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);
  //     
  //     print('🛒 buyNonConsumable returned: $success');
  //     
  //     if (!success) {
  //       _isRestoring = false; // Reset flag
  //       infoMessage.value = 'Failed to start purchase. Please try again.';
  //       print('❌ buyNonConsumable returned false');
  //     } else {
  //       print('✅ Purchase request sent to App Store');
  //       // Wait briefly for a pending event; if none, show troubleshooting help
  //       _awaitingAppStoreSheet = true;
  //       Future.delayed(const Duration(seconds: 6), () {
  //         if (_awaitingAppStoreSheet) {
  //           infoMessage.value = 'If you don\'t see Apple\'s purchase dialog: ensure you\'re signed into a Sandbox account in Settings → App Store, In‑App Purchases are allowed, and try again.';
  //         }
  //       });
  //     }
  //   } catch (e) {
  //     print('❌ Purchase error: $e');
  //     _isRestoring = false; // Reset flag
  //     infoMessage.value = 'Purchase failed. Please try again.';
  //   }
  // }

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
    
    print('🛒 ===== INITIATING NEW PURCHASE =====');
    print('🛒 Product: ${product.id}');
    print('🛒 Price: ${product.price}');
    print('🛒 User: ${FirebaseAuth.instance.currentUser?.uid}');
    if (promoOfferActive.value) {
      print('🎟️ Promo offer active: code=$_activePromoCode — continue with App Store flow');
    }
    
    // Explicitly set this as NOT a restore operation
    _isRestoring = false; 
    _lastPurchaseInitiatedAt = DateTime.now();
    infoMessage.value = 'Starting purchase...';
    
    try {
      // Create purchase parameter
      final purchaseParam = PurchaseParam(productDetails: product);
      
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
            infoMessage.value = 'If you don\'t see Apple\'s purchase dialog: ensure you\'re signed into a Sandbox account in Settings → App Store, In‑App Purchases are allowed, and try again.';
          }
        });
      }
    } catch (e) {
      print('❌ Purchase error: $e');
      _isRestoring = false; // Reset flag
      infoMessage.value = 'Purchase failed. Please try again.';
    }
    
    // Start purchase processing state with 5-second cooldown
    // _startPurchaseProcessing();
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
    // Show a custom dialog for code redemption
    // This approach works on both iOS and Android
    infoMessage.value = 'Tap the button below to enter your promo code';
    
    // TODO: In the future, we can implement a custom dialog here
    // For now, we'll show a message that guides the user
    print('🎫 Promo code redemption requested');
  }

  /// Shows Apple's native promo code redemption sheet
  Future<void> showPromoCodeDialog(BuildContext context) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      // For non-iOS platforms, show a simple message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Promo codes are only available on iOS')),
      );
      return;
    }
    
    try {
      infoMessage.value = 'Opening promo code redemption...';
      await presentAppleRedemptionSheetIfAvailable();
      infoMessage.value = 'Promo code redemption completed.';
    } catch (e) {
      print('❌ Error presenting Apple redemption sheet: $e');
      infoMessage.value = 'Unable to open promo code redemption.';
    }
  }

  // Prevent multiple simultaneous promo submissions
  bool _isProcessingPromo = false;

  /// Process the entered promo code
  Future<void> _processPromoCode(String code, BuildContext context) async {
    if (_isProcessingPromo) {
      return; // Ignore re-entries while processing
    }
    _isProcessingPromo = true;
    infoMessage.value = 'Processing promo code...';
    
    try {
      // 1) Validate with backend first
      final result = await _validatePromoCodeWithBackend(code);
      
      if (result['success'] == true) {
        // Mark promo offer active so UI hints $0.00 and flow continues via App Store
        _activePromoCode = code;
        promoOfferActive.value = true;
        
        // Present Apple's redemption sheet so the $0.00 offer is applied at checkout
        await presentAppleRedemptionSheetIfAvailable();
        
        // Inform user then they should proceed with the Monthly button
        HapticFeedback.mediumImpact();
        await _showPromoCodeSuccessDialog(context);
        infoMessage.value = 'Promo applied. Tap Start Monthly to complete at \$0.00.';
      } else {
        // Validation failed – show error only
        HapticFeedback.lightImpact();
        await _showPromoCodeErrorDialog(context, result['message'] ?? 'Invalid promo code. Please try again.');
        infoMessage.value = 'Promo code validation failed.';
      }
      
    } catch (e) {
      print('❌ Error processing promo code: $e');
      HapticFeedback.lightImpact();
      await _showPromoCodeErrorDialog(context, 'An error occurred while processing your code. Please try again.');
      infoMessage.value = 'Error processing promo code. Please try again.';
    } finally {
      _isProcessingPromo = false;
    }
  }

  /// Validate promo code with backend
  Future<Map<String, dynamic>> _validatePromoCodeWithBackend(String code) async {
    try {
      final callable = FirebaseFunctions.instance.httpsCallable('validatePromoCode');
      final result = await callable.call({
        'code': code,
        'userId': FirebaseAuth.instance.currentUser?.uid,
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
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

  /// Apply promo code entitlements to user
  Future<void> _applyPromoCodeEntitlements(String code, Map<String, dynamic> promoData) async {
    try {
      // Update user entitlements based on the promo code
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;
      
      // For MOMENTUM2025, grant 12 months of premium
      final expiresAt = DateTime.now().add(const Duration(days: 365));
      
      await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).set({
        'entitlements': {
          'subscription': {
            'active': true,
            'plan': 'promotional',
            'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
            'productId': 'promo_code_$code',
            'ownershipKey': 'promo_${currentUser.uid}_$code',
            'verifiedAt': FieldValue.serverTimestamp(),
            'expiresAt': Timestamp.fromDate(expiresAt),
            'autoRenewing': false,
            'promoCode': code,
          },
          'premiumUntil': Timestamp.fromDate(expiresAt),
        },
        'accountStatus': 'Premium Member',
        'premiumGrantedAt': FieldValue.serverTimestamp()
      }, SetOptions(merge: true));
      
      // Force refresh entitlements to update UI immediately
      await EntitlementsService.instance.refreshEntitlements();
      
      print('✅ Promo code entitlements applied successfully');
    } catch (e) {
      print('❌ Error applying promo code entitlements: $e');
    }
  }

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
    
    // Determine if this is actually a restore or new purchase
    final bool isRestoredStatus = p.status == PurchaseStatus.restored;
    final bool restoredButLikelyNewPurchase = !_isRestoring && _recentPurchaseInitiated() && isRestoredStatus;
    final bool isActualRestore = (isRestoredStatus && !restoredButLikelyNewPurchase) || _isRestoring;
    print('🔍 Purchase classification - Status: ${p.status}, _isRestoring: $_isRestoring, recentPurchaseInitiated: ${_recentPurchaseInitiated()}, Reclassified restore: $restoredButLikelyNewPurchase, Treating as restore: $isActualRestore');

    try {
      // Call cloud function to verify the purchase
      final callable = FirebaseFunctions.instance.httpsCallable('iapVerify');
      final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
      final receipt = _extractReceiptForBackend(p, platform);
      
      final result = await callable.call({
        'receipt': receipt,
        'platform': platform,
        'productId': p.productID,
        'isRestore': isActualRestore,
      });

      // Expecting { success: bool, message: string }
      final data = (result.data is Map) ? Map<String, dynamic>.from(result.data as Map) : <String, dynamic>{};
      final success = data['success'] == true;
      final message = (data['message'] ?? '').toString();

      if (success) {
        print('✅ Purchase verification successful, clearing debug override and updating entitlements');
        
        // Ensure any local override is cleared; rely on Firestore entitlement flip
        await EntitlementsService.instance.clearDebugOverride();
        
        print('✅ Debug override cleared, waiting for Firestore update...');
        
        // Force a refresh of the entitlements to ensure UI updates immediately
        await EntitlementsService.instance.refreshEntitlements();
        
        if (_isRestoring) {
          infoMessage.value = 'Restore completed. Premium active.';
          TopBanner.showSuccess('Restore completed');
        } else {
          infoMessage.value = 'Purchase successful. Premium unlocked.';
          TopBanner.showSuccess('Premium unlocked');
          
          // Show a more prominent success message
          TopBanner.showSuccess('🎉 Welcome to Premium! Your features are now unlocked.');
        }
        _isRestoring = false;
        
        // Log the current premium status for debugging
        print('🔍 Current premium status after purchase: ${EntitlementsService.instance.isPremium.value}');
      } else {
        // Map server messages to user-friendly text
        switch (message) {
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
                : 'Purchase verification failed. Please contact support.';
        }
      }
    } catch (e) {
      if (_isRestoring) {
        infoMessage.value = 'Error verifying restored purchases.';
      } else {
        infoMessage.value = 'Purchase verification failed. Please try again.';
      }
    }
    
    InAppPurchase.instance.completePurchase(p);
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

  Future<void> presentAppleRedemptionSheetIfAvailable() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final addition = InAppPurchase.instance.getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>();
      await addition.presentCodeRedemptionSheet();
    } catch (e) {
      print('❌ Unable to present Apple redemption sheet: $e');
    }
  }

  void dispose() {
    _purchaseSubscription?.cancel();
  }
}
