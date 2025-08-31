import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import '../../core/app_export.dart';
import '../../services/premium_upgrade_service.dart';

/// Global function to create a premium overlay with lock icon and unlock button
/// This can be reused across different screens that need premium gating
Widget buildPremiumOverlay({
  required Widget child,
  required bool isPremium,
  required VoidCallback onUnlockPressed,
  String? customMessage,
  String? customButtonText,
  String? customExplanation,
}) {
  if (isPremium) return child;

  return Stack(
    children: [
      // Show the original content but make it non-interactive
      IgnorePointer(child: child, ignoring: true),

      // Premium overlay
      Positioned.fill(
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock,
                  color: Colors.white,
                  size: 36,
                ),
                SizedBox(height: 8),
                Text(
                  customMessage ?? 'Premium Required',
                  style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 6),
                ElevatedButton(
                  onPressed: onUnlockPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.2.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    customButtonText ?? 'Unlock Premium',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  customExplanation ?? 'Your own data will replace the sample data once you upgrade to Premium.',
                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w400,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

/// Convenience function that uses PremiumUpgradeService for secure authentication-aware upgrade flow
Widget buildPremiumOverlayWithDialog({
  required Widget child,
  required bool isPremium,
  required BuildContext context,
  String? customMessage,
  String? customButtonText,
  String? customExplanation,
  String? returnRoute,
}) {
  return buildPremiumOverlay(
    child: child,
    isPremium: isPremium,
    customMessage: customMessage,
    customButtonText: customButtonText,
    customExplanation: customExplanation,
    onUnlockPressed: () {
      // Use PremiumUpgradeService to handle authentication checks
      PremiumUpgradeService.initiateUpgrade(context, returnRoute: returnRoute);
    },
  );
}
