import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_export.dart';

/// Welcome modal shown once after onboarding completion
/// Guides users through 3 key actions to get the most out of ProsperPro
class WelcomeModal extends StatefulWidget {
  const WelcomeModal({super.key});

  @override
  State<WelcomeModal> createState() => _WelcomeModalState();
}

class _WelcomeModalState extends State<WelcomeModal>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late List<AnimationController> _cardControllers;

  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late List<Animation<double>> _cardAnimations;

  @override
  void initState() {
    super.initState();

    // Main modal animations
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 400),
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
      curve: Curves.easeOutBack,
    ));

    // Card staggered animations (3 cards)
    _cardControllers = List.generate(
      3,
      (index) => AnimationController(
        duration: const Duration(milliseconds: 400),
        vsync: this,
      ),
    );

    _cardAnimations = _cardControllers.map((controller) {
      return Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: controller,
        curve: Curves.easeOut,
      ));
    }).toList();

    // Start animations with stagger
    _startAnimations();
  }

  void _startAnimations() async {
    _fadeController.forward();
    _scaleController.forward();

    // Stagger card animations
    for (int i = 0; i < _cardControllers.length; i++) {
      await Future.delayed(Duration(milliseconds: 100 + (i * 100)));
      if (mounted) {
        _cardControllers[i].forward();
      }
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    for (var controller in _cardControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _onDismiss() async {
    HapticFeedback.lightImpact();
    
    // Save "seen" status to SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('seen_welcome_modal', true);
      debugPrint('✅ Welcome modal marked as seen');
    } catch (e) {
      debugPrint('⚠️ Failed to save welcome modal status: $e');
    }

    if (mounted) {
      Navigator.pop(context);
    }
  }

  void _onAddAccountPressed() async {
    HapticFeedback.mediumImpact();
    debugPrint('🎯 Welcome Modal: Add Account pressed');
    
    await _onDismiss();
    
    if (mounted) {
      // Navigate to Account Management
      Navigator.pushNamed(context, AppRoutes.accountManagement);
    }
  }

  void _onLoginPressed() async {
    HapticFeedback.mediumImpact();
    debugPrint('🎯 Welcome Modal: Log In pressed');
    
    await _onDismiss();
    
    if (mounted) {
      // Navigate to Settings (which will show auth dialog if not logged in)
      Navigator.pushNamed(context, AppRoutes.settings);
    }
  }

  void _onPremiumPressed() async {
    HapticFeedback.mediumImpact();
    debugPrint('🎯 Welcome Modal: Premium pressed');
    
    await _onDismiss();
    
    if (mounted) {
      // Navigate to Paywall
      Navigator.pushNamed(
        context,
        AppRoutes.paywall,
        arguments: AppRoutes.dashboard, // Return to dashboard after
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return WillPopScope(
      onWillPop: () async {
        await _onDismiss();
        return false;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 4.h),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: 400,
                maxHeight: 85.h,
              ),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(theme),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildActionCard(
                            theme: theme,
                            icon: Icons.account_balance,
                            iconColor: const Color(0xFF4CAF50), // Green
                            title: 'Add Your First Account',
                            description: 'See accounts payoff timelines and try the app - no login needed!',
                            buttonText: 'Add Account Now',
                            onPressed: _onAddAccountPressed,
                            index: 0,
                          ),
                          SizedBox(height: 2.h),
                          _buildActionCard(
                            theme: theme,
                            icon: Icons.person,
                            iconColor: const Color(0xFF2196F3), // Blue
                            title: 'Sign In for More Features',
                            description: 'Sync across devices & unlock 80% of features - free!',
                            buttonText: 'Log In / Sign Up',
                            onPressed: _onLoginPressed,
                            index: 1,
                          ),
                          SizedBox(height: 2.h),
                          _buildActionCard(
                            theme: theme,
                            icon: Icons.workspace_premium,
                            iconColor: const Color(0xFFFFB300), // Gold
                            title: 'Unlock Premium Features',
                            description: 'Access Rewards, A.I. Features & more!',
                            buttonText: 'Explore Premium',
                            onPressed: _onPremiumPressed,
                            index: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildFooter(theme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Container(
      padding: EdgeInsets.fromLTRB(6.w, 4.h, 6.w, 2.h),
      child: Column(
        children: [
          // Emoji celebration
          Text(
            '🎉',
            style: TextStyle(fontSize: 48),
          ),
          SizedBox(height: 2.h),
          // Title
          Text(
            'Welcome to ProsperPro!',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 24,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 1.h),
          // Subtitle
          Text(
            'Here\'s the best way to get started:',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.textTheme.bodySmall?.color,
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required ThemeData theme,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
    required String buttonText,
    required VoidCallback onPressed,
    required int index,
  }) {
    return FadeTransition(
      opacity: _cardAnimations[index],
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.3),
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: _cardControllers[index],
          curve: Curves.easeOut,
        )),
        child: Container(
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.dividerColor.withOpacity(0.1),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 32,
                ),
              ),
              SizedBox(height: 2.h),
              // Title
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              SizedBox(height: 1.h),
              // Description
              Text(
                description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.textTheme.bodySmall?.color,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              SizedBox(height: 2.h),
              // CTA Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: iconColor,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 1.5.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  child: Text(
                    buttonText,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(ThemeData theme) {
    return Container(
      padding: EdgeInsets.fromLTRB(6.w, 2.h, 6.w, 4.h),
      child: Column(
        children: [
          // Primary dismiss button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _onDismiss,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 1.8.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 3,
              ),
              child: const Text(
                'I\'ll explore on my own',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SizedBox(height: 1.h),
          // Secondary dismiss text button
          /*TextButton(
            onPressed: _onDismiss,
            child: Text(
              'I\'ll explore on my own',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodySmall?.color,
                fontSize: 14,
              ),
            ),
          ),*/
        ],
      ),
    );
  }
}

/// Convenience function to show the welcome modal
/// Returns a Future that completes when the modal is closed
Future<void> showWelcomeModal(BuildContext context) async {
  debugPrint('🎉 [WelcomeModal] Showing welcome modal');
  
  return showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withOpacity(0.5),
    builder: (context) => const WelcomeModal(),
  );
}

