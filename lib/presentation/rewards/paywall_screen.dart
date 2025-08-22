import 'package:flutter/material.dart';
import '../../core/app_export.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  void _entitlementListener() {
    if (!mounted) return;
    if (EntitlementsService.instance.isPremium.value) {
      print('🎉 Premium unlocked in paywall screen!');
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('🎉 Premium unlocked! Welcome to ProsperPro Premium!'),
          backgroundColor: AppTheme.getSuccessColor(),
          duration: const Duration(seconds: 3),
        ),
      );
      
      // Replace paywall with Rewards so user lands there after purchase/restore
      Navigator.pushReplacementNamed(context, AppRoutes.rewards);
    }
  }
  @override
  void initState() {
    super.initState();
    PurchaseService.instance.loadProducts();
    PurchaseService.instance.startListeningPurchases();
    EntitlementsService.instance.isPremium.addListener(_entitlementListener);
    // Re-query after a short delay in case the store takes time on first launch
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && PurchaseService.instance.premiumProduct.value == null) {
        PurchaseService.instance.loadProducts();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.lightTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Unlock Premium'),
        backgroundColor: const Color(0xFF70A1C0),
      ),
      body: ValueListenableBuilder<bool>(
        valueListenable: PurchaseService.instance.storeAvailable,
        builder: (context, storeAvailable, _) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ProsperPro Premium', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Unlock Achievements & Rewards, and ProsperPal (AI) early access.', style: theme.textTheme.bodyMedium),
                const SizedBox(height: 24),
                _buildBenefits(theme),
                const Spacer(),
                if (!storeAvailable) _buildStoreUnavailable(theme) else _buildPriceCta(theme),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    EntitlementsService.instance.isPremium.removeListener(_entitlementListener);
    super.dispose();
  }

  Widget _buildBenefits(ThemeData theme) {
    final items = [
      ['emoji_events', 'Achievements & Rewards', 'Full access to premium rewards and achievement perks'],
      ['smart_toy', 'ProsperPal (AI)', 'Personalized insights (coming soon)'],
      ['trending_up', 'Advanced analytics', 'Deeper reports and insights'],
    ];
    return Column(
      children: items.map((e) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            CustomIconWidget(iconName: e[0], color: theme.colorScheme.primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e[1], style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  Text(e[2], style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      )).toList(),
    );
  }

  Widget _buildStoreUnavailable(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('Store unavailable. Try again on a physical device.', style: theme.textTheme.bodyMedium),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(backgroundColor: theme.colorScheme.primary, foregroundColor: theme.colorScheme.onPrimary),
          child: const Text('Back'),
        ),
      ],
    );
  }

  Widget _buildPriceCta(ThemeData theme) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: PurchaseService.instance.notFoundIds,
      builder: (context, notFound, __) {
        return ValueListenableBuilder<ProductDetails?>(
          valueListenable: PurchaseService.instance.premiumProduct,
          builder: (context, pd, _) {
            final price = pd?.price ?? '—';
            final isPremium = EntitlementsService.instance.isPremium.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pd == null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notFound.isNotEmpty
                              ? 'Product not found: ${notFound.join(', ')}'
                              : 'Loading product…',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        ValueListenableBuilder<String?>(
                          valueListenable: PurchaseService.instance.infoMessage,
                          builder: (_, msg, __) => msg == null
                              ? const SizedBox.shrink()
                              : Text(msg, style: theme.textTheme.bodySmall?.copyWith(color: Colors.black87)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: (pd == null || isPremium)
                      ? null
                      : () => PurchaseService.instance.buyPremium(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPremium ? Colors.grey : theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(isPremium ? 'Premium Active' : 'Unlock Premium • $price'),
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<String?>(
                  valueListenable: PurchaseService.instance.infoMessage,
                  builder: (_, msg, __) => msg == null
                      ? const SizedBox.shrink()
                      : Text(msg, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                ),
                TextButton(
                  onPressed: () => PurchaseService.instance.restorePurchases(),
                  child: const Text('Restore Purchases'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}


