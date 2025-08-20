import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'entitlements_service.dart';
import '../navigation.dart';

/// Minimal purchase scaffolding for product discovery (no purchase flow yet).
class PurchaseService {
  PurchaseService._internal();
  static final PurchaseService instance = PurchaseService._internal();

  static const String iosPremiumId = 'com.prosperpro.premium_unlock';
  static const String androidPremiumId = 'premium_unlock';

  final ValueNotifier<bool> storeAvailable = ValueNotifier<bool>(false);
  final ValueNotifier<ProductDetails?> premiumProduct = ValueNotifier<ProductDetails?>(null);
  final ValueNotifier<List<String>> notFoundIds = ValueNotifier<List<String>>(<String>[]);
  final ValueNotifier<String?> infoMessage = ValueNotifier<String?>(null);
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  Future<void> loadProducts() async {
    premiumProduct.value = null;
    notFoundIds.value = <String>[];
    if (kIsWeb) {
      storeAvailable.value = false;
      return;
    }
    final bool available = await InAppPurchase.instance.isAvailable();
    storeAvailable.value = available;
    if (!available) return;

    final Set<String> ids = {
      defaultTargetPlatform == TargetPlatform.iOS ? iosPremiumId : androidPremiumId,
    };
    try {
      final response = await InAppPurchase.instance.queryProductDetails(ids);
      notFoundIds.value = response.notFoundIDs.toList(growable: false);
      if (response.productDetails.isEmpty) {
        premiumProduct.value = null;
        return;
      }
      premiumProduct.value = response.productDetails.first;
    } catch (_) {
      // Keep UI in a recoverable state
      premiumProduct.value = null;
    }
  }

  void startListeningPurchases() {
    _purchaseSubscription?.cancel();
    _purchaseSubscription = InAppPurchase.instance.purchaseStream.listen((purchases) {
      for (final p in purchases) {
        switch (p.status) {
          case PurchaseStatus.pending:
            infoMessage.value = 'Processing purchase…';
            break;
          case PurchaseStatus.purchased:
          case PurchaseStatus.restored:
            _handleVerifiedPurchase(p);
            infoMessage.value = p.status == PurchaseStatus.purchased
                ? 'Purchase successful. Premium unlocked.'
                : 'Restore completed. Premium active.';
            // Global top banner via ScaffoldMessenger on root navigator
            final ctx = AppNavigator.key.currentContext;
            if (ctx != null) {
              ScaffoldMessenger.of(ctx).clearSnackBars();
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  margin: const EdgeInsets.only(top: 16, left: 12, right: 12),
                  elevation: 2,
                  dismissDirection: DismissDirection.up,
                  duration: const Duration(seconds: 2),
                  backgroundColor: Colors.green,
                  content: Text(
                    p.status == PurchaseStatus.purchased
                        ? 'Premium unlocked'
                        : 'Restore completed',
                  ),
                ),
              );
            }
            break;
          case PurchaseStatus.error:
            InAppPurchase.instance.completePurchase(p);
            infoMessage.value = 'Purchase error. Please try again.';
            break;
          case PurchaseStatus.canceled:
            infoMessage.value = 'Purchase canceled.';
            break;
          // no-op for other statuses
        }
      }
    }, onDone: () {}, onError: (_) {});
  }

  Future<void> buyPremium() async {
    final product = premiumProduct.value;
    if (product == null) return;
    if (EntitlementsService.instance.isPremium.value) {
      infoMessage.value = 'Already Premium.';
      return;
    }
    if (FirebaseAuth.instance.currentUser == null) {
      infoMessage.value = 'Please sign in to purchase.';
      return;
    }
    final purchaseParam = PurchaseParam(productDetails: product);
    await InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);
  }

  Future<void> restorePurchases() async {
    infoMessage.value = 'Restoring purchases…';
    await InAppPurchase.instance.restorePurchases();
  }

  Future<void> _handleVerifiedPurchase(PurchaseDetails p) async {
    try {
      // DEV STUB: call cloud function to grant premium without real validation
      final callable = FirebaseFunctions.instance.httpsCallable('iapVerify');
      final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
      final receipt = _extractReceiptForBackend(p, platform);
      await callable.call({
        'receipt': receipt,
        'platform': platform,
        'productId': p.productID,
      });
      EntitlementsService.instance.setDebugPremium(true);
    } catch (_) {}
    InAppPurchase.instance.completePurchase(p);
  }

  /// Extracts the correct receipt data per platform for backend verification.
  /// iOS: forward serverVerificationData (base64 app/transaction receipt)
  /// Android: ensure we send the purchaseToken; parse JSON if needed.
  String _extractReceiptForBackend(PurchaseDetails p, String platform) {
    final data = p.verificationData.serverVerificationData;
    if (platform == 'ios') return data;
    // Android: serverVerificationData should be the purchaseToken.
    // Some integrations may return a JSON payload; attempt to parse.
    try {
      if (data.trim().startsWith('{')) {
        final decoded = jsonDecode(data) as Map<String, dynamic>;
        final token = decoded['purchaseToken'] ?? decoded['token'];
        if (token is String && token.isNotEmpty) return token;
      }
    } catch (_) {}
    return data;
  }

  void dispose() {
    _purchaseSubscription?.cancel();
  }
}


