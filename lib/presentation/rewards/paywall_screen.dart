import 'package:flutter/material.dart';
import '../../core/app_export.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:sizer/sizer.dart';

class PaywallScreen extends StatefulWidget {
  final String? returnRoute; // Route to return to after purchase
  
  const PaywallScreen({super.key, this.returnRoute});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  void _entitlementListener() {
    if (!mounted) return;
    if (EntitlementsService.instance.isPremium.value) {
      debugPrint('[Paywall] 🎉 Premium unlocked in paywall screen!');
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('🎉 Premium unlocked! Welcome to ProsperPro Premium!'),
          backgroundColor: AppTheme.getSuccessColor(),
          duration: const Duration(seconds: 3),
        ),
      );
      
      debugPrint('[Paywall] ✅ Purchase successful - returning result to parent screen');
      debugPrint('[Paywall] 🔄 Using Navigator.pop(context, true) instead of pushReplacementNamed');
      
      // Return result to parent screen instead of pushing new route
      Navigator.pop(context, true);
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
      // TEMPORARILY CHANGED - Only check monthly product for Apple App Store approval
      if (mounted && (PurchaseService.instance.premiumProductMonthly.value == null)) {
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
          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ProsperPro Premium', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Unlock Achievements & Rewards, and ProsperPal (AI) early access.', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 24),
                  _buildBenefits(theme),
                  const SizedBox(height: 24),
                  if (!storeAvailable) _buildStoreUnavailable(theme) else _buildPriceCta(theme),
                ],
              ),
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
    // TEMPORARILY CHANGED - Using monthly product instead of lifetime for Apple App Store approval
    return ValueListenableBuilder<ProductDetails?>(
      valueListenable: PurchaseService.instance.premiumProductMonthly,
      builder: (context, pd, _) {
        final isPremium = EntitlementsService.instance.isPremium.value;
        final price = pd?.price ?? '...';
        
        return Column(
          children: [
            // TEMPORARILY COMMENTED OUT - Lifetime Premium for Apple App Store approval
            // // Lifetime Option
            // Container(
            //   padding: EdgeInsets.all(4.w),
            //   decoration: BoxDecoration(
            //     color: theme.colorScheme.primaryContainer.withValues(alpha: 0.1),
            //     borderRadius: BorderRadius.circular(16),
            //     border: Border.all(
            //       color: theme.colorScheme.primary.withValues(alpha: 0.2),
            //       width: 2,
            //     ),
            //   ),
            //   child: Column(
            //     children: [
            //       Row(
            //         children: [
            //           Icon(Icons.star, color: Colors.amber, size: 24),
            //           SizedBox(width: 2.w),
            //           Expanded(
            //             child: Column(
            //               crossAxisAlignment: CrossAxisAlignment.start,
            //               children: [
            //                 Text(
            //                   'Lifetime Premium',
            //                   style: theme.textTheme.titleMedium?.copyWith(
            //                     fontWeight: FontWeight.w700,
            //                   ),
            //                 ),
            //                 Text(
            //                   'One-time payment, forever access',
            //                   style: theme.textTheme.bodySmall?.copyWith(
            //                     color: theme.colorScheme.onSurfaceVariant,
            //                   ),
            //                 ),
            //               ],
            //             ),
            //           ),
            //         ],
            //       ),
            //       SizedBox(height: 2.h),
            //       ElevatedButton(
            //         onPressed: (pd == null || isPremium)
            //             ? null
            //             : () => PurchaseService.instance.buyPremiumProduct(pd!),
            //         style: ElevatedButton.styleFrom(
            //           backgroundColor: isPremium ? Colors.grey : Colors.amber,
            //           foregroundColor: isPremium ? Colors.white70 : Colors.white,
            //           padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 32),
            //           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            //         ),
            //         child: Text(isPremium ? 'Premium Active' : 'Unlock Lifetime • $price'),
            //       ),
            //     ],
            //   ),
            // ),
            // 
            // SizedBox(height: 3.h),
            
            // Monthly Option
            ValueListenableBuilder<ProductDetails?>(
              valueListenable: PurchaseService.instance.premiumProductMonthly,
              builder: (context, monthlyPd, _) {
                final monthlyPrice = monthlyPd?.price ?? '...';
                
                return Container(
                  padding: EdgeInsets.all(4.w),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: theme.colorScheme.secondary.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.repeat, color: theme.colorScheme.secondary, size: 24),
                          SizedBox(width: 2.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Monthly Premium',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Flexible monthly billing',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      ValueListenableBuilder<bool>(
                        valueListenable: PurchaseService.instance.promoOfferActive,
                        builder: (context, promoActive, __) {
                          final buttonLabel = promoActive
                              ? 'Start Monthly • \$0.00/month'
                              : 'Start Monthly • $monthlyPrice/month';
                          return Column(
                            children: [
                              ElevatedButton(
                                onPressed: (monthlyPd == null || isPremium)
                                    ? null
                                    : () => PurchaseService.instance.buyPremiumProduct(monthlyPd!),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isPremium ? Colors.grey : theme.colorScheme.secondary,
                                  foregroundColor: isPremium ? Colors.white70 : Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 32),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(isPremium ? 'Premium Active' : buttonLabel),
                              ),
                              if (promoActive)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Text(
                                    'Promo applied. Complete purchase via Apple to activate.',
                                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
            
            SizedBox(height: 2.h),
            
            // Info message
            ValueListenableBuilder<String?>(
              valueListenable: PurchaseService.instance.infoMessage,
              builder: (_, msg, __) => msg == null
                  ? const SizedBox.shrink()
                  : Text(msg, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            ),
            
            SizedBox(height: 1.h),
            // Subscription disclaimer
            Text(
              'Auto‑renewing. Cancel anytime in Settings → Subscriptions.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),

            SizedBox(height: 1.h),
            
            TextButton(
              onPressed: () => PurchaseService.instance.restorePurchases(),
              child: const Text('Restore Purchases'),
            ),
            
            SizedBox(height: 1.h),
            
            TextButton(
              onPressed: () => PurchaseService.instance.showNativeCodeRedemptionSheet(context),
              child: const Text('🎟️ Redeem a Code'),
            ),

            // EULA link moved to Settings page alongside Privacy Policy and Terms of Service
          ],
        );
      },
    );
  }
}


