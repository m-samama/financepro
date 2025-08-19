import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// Minimal purchase scaffolding for product discovery (no purchase flow yet).
class PurchaseService {
  PurchaseService._internal();
  static final PurchaseService instance = PurchaseService._internal();

  static const String iosPremiumId = 'com.prosperpro.premium_unlock';
  static const String androidPremiumId = 'premium_unlock';

  final ValueNotifier<bool> storeAvailable = ValueNotifier<bool>(false);
  final ValueNotifier<ProductDetails?> premiumProduct = ValueNotifier<ProductDetails?>(null);
  final ValueNotifier<List<String>> notFoundIds = ValueNotifier<List<String>>(<String>[]);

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

    final response = await InAppPurchase.instance.queryProductDetails({
      iosPremiumId,
      androidPremiumId,
    });
    notFoundIds.value = response.notFoundIDs.toList(growable: false);
    if (response.productDetails.isEmpty) {
      premiumProduct.value = null;
      return;
    }
    // Prefer iOS id if present; else Android
    ProductDetails? selected;
    for (final p in response.productDetails) {
      if (p.id == iosPremiumId) {
        selected = p;
        break;
      }
    }
    selected ??= response.productDetails.first;
    premiumProduct.value = selected;
  }
}


