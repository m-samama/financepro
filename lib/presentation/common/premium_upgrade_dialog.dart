import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../rewards/paywall_screen.dart';

Future<bool?> showPremiumUpgradeDialog(BuildContext context, {String? returnRoute}) async {
  final theme = AppTheme.lightTheme;
  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h),
        child: Padding(
          padding: EdgeInsets.all(5.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.star, color: Colors.amber, size: 24),
                  SizedBox(width: 2.w),
                  Expanded(
                    child: Text(
                      'Premium Required',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 1.h),
              Text(
                'Upgrade to Premium to unlock:',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              SizedBox(height: 2.h),
              _buildPremiumFeature(theme, 'QR Code Rewards', 'Get instant rewards at partner locations'),
              _buildPremiumFeature(theme, 'Plaid Integration', 'Connect all your accounts automatically'),
              _buildPremiumFeature(theme, 'Advanced Analytics', 'Get detailed insights into your finances'),
              _buildPremiumFeature(theme, 'Priority Support', '24/7 customer support'),
              SizedBox(height: 2.h),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Maybe Later'),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () async {
                      debugPrint('[PremiumDialog] Upgrade Now pressed - returnRoute: $returnRoute');
                      debugPrint('[PremiumDialog] Closing dialog and navigating to paywall');
                      Navigator.pop(context);
                      
                      debugPrint('[PremiumDialog] Navigating to paywall and awaiting result');
                      final purchased = await Navigator.push<bool>(context, MaterialPageRoute<bool>(
                        builder: (context) => PaywallScreen(returnRoute: returnRoute),
                      ));
                      
                      debugPrint('[PremiumDialog] Paywall returned result: $purchased');
                      
                      // Return the purchase result to the parent screen
                      Navigator.pop(context, purchased);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.6.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Upgrade Now'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _buildPremiumFeature(ThemeData theme, String title, String description) {
  return Padding(
    padding: EdgeInsets.only(bottom: 1.h),
    child: Row(
      children: [
        Icon(
          Icons.check_circle,
          color: Colors.green,
          size: 20,
        ),
        SizedBox(width: 2.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}


