import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import '../../core/app_export.dart';

/// Dialog shown when user tries to upgrade without being authenticated
/// Provides clear guidance and navigation options for login
class LoginRequiredDialog extends StatefulWidget {
  final String? returnRoute;
  final VoidCallback? onLoginSuccess;

  const LoginRequiredDialog({
    super.key,
    this.returnRoute,
    this.onLoginSuccess,
  });

  @override
  State<LoginRequiredDialog> createState() => _LoginRequiredDialogState();
}

class _LoginRequiredDialogState extends State<LoginRequiredDialog> with TickerProviderStateMixin {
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
    
    // Track dialog shown for analytics
    _trackDialogShown();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  /// Track when dialog is displayed for analytics
  void _trackDialogShown() {
    debugPrint('Analytics: LoginRequiredDialog shown');
    // TODO: Replace with actual analytics service call
    // AnalyticsService.trackEvent('login_required_dialog_shown', {
    //   'screen': widget.returnRoute ?? 'unknown',
    //   'timestamp': DateTime.now().toIso8601String(),
    // });
  }

  /// Track when user taps login button for analytics
  void _trackLoginButtonTapped() {
    debugPrint('Analytics: Login button tapped in LoginRequiredDialog');
    // TODO: Replace with actual analytics service call
    // AnalyticsService.trackEvent('login_button_tapped', {
    //   'screen': widget.returnRoute ?? 'unknown',
    //   'timestamp': DateTime.now().toIso8601String(),
    //   'action': 'navigate_to_settings',
    // });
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
    final theme = AppTheme.lightTheme;
    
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
                    // Header with lock icon
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          color: Colors.orange,
                          size: 24,
                        ),
                        SizedBox(width: 2.w),
                        Expanded(
                          child: Text(
                            'Login Required',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    SizedBox(height: 1.h),
                    
                    // Explanation text
                    Text(
                      'You must be logged in to access Premium features:',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    
                    SizedBox(height: 2.h),
                    
                    // Feature list
                    _buildFeatureItem(theme, '🔐 Secure Account', 'Your data stays private and secure'),
                    _buildFeatureItem(theme, '💎 Premium Access', 'Unlock all premium features'),
                    _buildFeatureItem(theme, '📱 Sync Across Devices', 'Access your data anywhere'),
                    _buildFeatureItem(theme, '🎯 Personalized Experience', 'Tailored to your financial goals'),
                    
                    SizedBox(height: 2.h),
                    
                    // Action buttons - stacked vertically to prevent overflow
                    Column(
                      children: [
                        // Primary action button (full width)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: (_isNavigating || _isDialogClosing) ? null : () {
                              debugPrint('[LoginRequiredDialog] Login pressed - navigating to settings');
                              _handleLoginPressed(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.6.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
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
                                : const Text('Log In to Unlock Premium'),
                          ),
                        ),
                        
                        SizedBox(height: 1.h),
                        
                        // Secondary action button (centered)
                        TextButton(
                          onPressed: (_isNavigating || _isDialogClosing) ? null : () {
                            _handleMaybeLaterPressed(context);
                          },
                          child: const Text('Maybe Later'),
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

  /// Build individual feature item with icon and description
  Widget _buildFeatureItem(ThemeData theme, String title, String description) {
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

  /// Handle maybe later button press with navigation guard
  void _handleMaybeLaterPressed(BuildContext context) async {
    if (_isDialogClosing) return;
    
    // Provide haptic feedback
    HapticFeedback.lightImpact();
    
    debugPrint('[LoginRequiredDialog] Maybe Later pressed - closing dialog');
    setState(() {
      _isDialogClosing = true;
    });
    
    // Animate exit before closing
    await _animateExit();
    
    if (mounted) {
      Navigator.pop(context);
    }
  }

  /// Handle login button press with proper navigation, clean backstack, and analytics
  void _handleLoginPressed(BuildContext context) async {
    if (_isDialogClosing) return;
    
    // Provide haptic feedback
    HapticFeedback.mediumImpact();
    
    try {
      debugPrint('[LoginRequiredDialog] 🚀 Initiating login flow...');
      
      // Track the action for analytics
      _trackLoginButtonTapped();
      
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
      
      // Close the current dialog
      Navigator.pop(context);
      
      // Clean navigation: pop to dashboard, then push settings
      // This prevents multiple settings screens from stacking
      Navigator.popUntil(context, ModalRoute.withName(AppRoutes.dashboard));
      Navigator.pushNamed(context, AppRoutes.settings);
      
      debugPrint('[LoginRequiredDialog] ✅ Login navigation initiated - user taken to settings');
      
    } catch (e) {
      debugPrint('[LoginRequiredDialog] 💥 Error navigating to settings: $e');
      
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
            content: const Text('Unable to open settings screen. Please try again.'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
}

/// Convenience function to show the login required dialog
/// Returns a Future that completes when the dialog is closed
Future<void> showLoginRequiredDialog(
  BuildContext context, {
  String? returnRoute,
  VoidCallback? onLoginSuccess,
}) async {
  debugPrint('[LoginRequiredDialog] 📱 Showing login required dialog');
  debugPrint('[LoginRequiredDialog] 📍 Return route: $returnRoute');
  
  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (context) => LoginRequiredDialog(
      returnRoute: returnRoute,
      onLoginSuccess: onLoginSuccess,
    ),
  );
}
