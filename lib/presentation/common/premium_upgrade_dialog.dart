import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../rewards/paywall_screen.dart';

/// Premium upgrade dialog - shows premium features and initiates upgrade flow
/// Note: Authentication is now handled by PremiumUpgradeService before this dialog is shown
/// This dialog focuses solely on premium features and upgrade initiation
Future<bool?> showPremiumUpgradeDialog(BuildContext context, {String? returnRoute}) async {
  final theme = AppTheme.lightTheme;
  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      return _PremiumUpgradeDialogContent(
        theme: theme,
        returnRoute: returnRoute,
      );
    },
  );
}

/// Enhanced premium upgrade dialog with loading states and animations
class _PremiumUpgradeDialogContent extends StatefulWidget {
  final ThemeData theme;
  final String? returnRoute;

  const _PremiumUpgradeDialogContent({
    required this.theme,
    this.returnRoute,
  });

  @override
  State<_PremiumUpgradeDialogContent> createState() => _PremiumUpgradeDialogContentState();
}

class _PremiumUpgradeDialogContentState extends State<_PremiumUpgradeDialogContent>
    with TickerProviderStateMixin {
  bool _isNavigating = false;
  bool _isDialogClosing = false; // Navigation guard
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    // Initialize animations
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));
    
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    ));
    
    // Start animations
    _fadeController.forward();
    _scaleController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  /// Animate dialog exit before closing
  Future<void> _animateExit() async {
    await Future.wait([
      _fadeController.reverse(),
      _scaleController.reverse(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_fadeController, _scaleController]),
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Dialog(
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
                            style: widget.theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      'Upgrade to Premium to unlock:',
                      style: widget.theme.textTheme.bodyMedium?.copyWith(color: widget.theme.colorScheme.onSurfaceVariant),
                    ),
                    SizedBox(height: 2.h),
                    _buildPremiumFeature(widget.theme, 'QR Code Rewards', 'Get instant rewards at partner locations'),
                    _buildPremiumFeature(widget.theme, 'Plaid Integration', 'Connect all your accounts automatically'),
                    _buildPremiumFeature(widget.theme, 'Advanced Analytics', 'Get detailed insights into your finances'),
                    _buildPremiumFeature(widget.theme, 'Priority Support', '24/7 customer support'),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        TextButton(
                          onPressed: (_isNavigating || _isDialogClosing) ? null : () {
                            _handleMaybeLaterPressed(context);
                          },
                          child: const Text('Maybe Later'),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: (_isNavigating || _isDialogClosing) ? null : () async {
                            await _handleUpgradePressed(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.6.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isNavigating
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Text('Upgrade Now'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Handle maybe later button press with navigation guard
  void _handleMaybeLaterPressed(BuildContext context) async {
    if (_isDialogClosing) return;
    
    // Provide haptic feedback
    HapticFeedback.lightImpact();
    
    debugPrint('[PremiumDialog] Maybe Later pressed - closing dialog');
    setState(() {
      _isDialogClosing = true;
    });
    
    // Animate exit before closing
    await _animateExit();
    
    if (mounted) {
      Navigator.pop(context);
    }
  }

  /// Handle upgrade button press with loading state and navigation guard
  Future<void> _handleUpgradePressed(BuildContext context) async {
    if (_isDialogClosing) return;
    
    // Provide haptic feedback
    HapticFeedback.mediumImpact();
    
    try {
      debugPrint('[PremiumDialog] Upgrade Now pressed - returnRoute: ${widget.returnRoute}');
      
      // Set loading state
      setState(() {
        _isNavigating = true;
      });
      
      // Add a small delay to show loading state
      await Future.delayed(const Duration(milliseconds: 300));
      
      if (!mounted) return;
      
      // Set dialog closing flag to prevent multiple actions
      setState(() {
        _isDialogClosing = true;
      });
      
      // Animate exit before closing
      await _animateExit();
      
      if (!mounted) return;
      
      debugPrint('[PremiumDialog] Closing dialog and navigating to paywall');
      Navigator.pop(context);
      
      debugPrint('[PremiumDialog] Navigating to paywall and awaiting result');
      final purchased = await Navigator.push<bool>(context, MaterialPageRoute<bool>(
        builder: (context) => PaywallScreen(returnRoute: widget.returnRoute),
      ));
      
      debugPrint('[PremiumDialog] Paywall returned result: $purchased');
      
      // Return the purchase result to the parent screen
      Navigator.pop(context, purchased);
      
    } catch (e) {
      debugPrint('[PremiumDialog] 💥 Error in upgrade flow: $e');
      
      // Reset loading state
      if (mounted) {
        setState(() {
          _isNavigating = false;
          _isDialogClosing = false;
        });
      }
      
      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Unable to start upgrade process. Please try again.'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  /// Build individual premium feature item with icon and description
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
}