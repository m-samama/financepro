import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_export.dart';


class ManageSubscriptionScreen extends StatefulWidget {
  const ManageSubscriptionScreen({super.key});

  @override
  State<ManageSubscriptionScreen> createState() => _ManageSubscriptionScreenState();
}

class _ManageSubscriptionScreenState extends State<ManageSubscriptionScreen> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.lightTheme;

    return ValueListenableBuilder<SubscriptionData?>(
      valueListenable: SubscriptionService.instance.subscriptionData,
      builder: (context, subscriptionData, child) {
        return _buildScaffold(theme, subscriptionData);
      },
    );
  }

  Widget _buildScaffold(ThemeData theme, SubscriptionData? subscriptionData) {

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Manage Subscription',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.onPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: const Color(0xFF70A1C0),
        elevation: 2,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: CustomIconWidget(
            iconName: 'arrow_back',
            color: theme.colorScheme.onPrimary,
            size: 24,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(4.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCurrentPlanCard(theme, subscriptionData),
                  SizedBox(height: 3.h),
                  if (subscriptionData?.canUpgradeToLifetime() == true)
                    _buildUpgradeSection(theme),
                  if (subscriptionData?.showManageOptions() == true)
                    _buildManageSection(theme, subscriptionData!),
                  SizedBox(height: 2.h),
                  // _buildLegalLinks(theme), // Moved to paywall for visibility pre-purchase
                  // _buildHelpSection(theme), // Commented out until help website is ready
                ],
              ),
            ),
    );
  }

  Widget _buildCurrentPlanCard(ThemeData theme, SubscriptionData? data) {
    String title;
    String subtitle;
    Color cardColor;
    IconData icon;

    if (data == null) {
      title = 'Standard Plan';
      subtitle = 'Limited features';
      cardColor = Colors.grey;
      icon = Icons.person;
    } else {
      title = data.getDisplayTitle();
      subtitle = data.getDisplaySubtitle();
      
      if (data.isLifetime) {
        cardColor = Colors.amber;
        icon = Icons.star;
      } else {
        switch (data.status) {
          case SubscriptionStatus.active:
            cardColor = const Color(0xFF70A1C0);
            icon = Icons.card_membership;
            break;
          case SubscriptionStatus.cancelled:
            cardColor = Colors.orange;
            icon = Icons.schedule;
            break;
          case SubscriptionStatus.expired:
          case SubscriptionStatus.revoked:
            cardColor = Colors.grey;
            icon = Icons.error_outline;
            break;
          case SubscriptionStatus.paymentFailed:
            cardColor = Colors.red;
            icon = Icons.warning;
            break;
          case SubscriptionStatus.gracePeriod:
            cardColor = Colors.orange;
            icon = Icons.access_time;
            break;
          case SubscriptionStatus.onHold:
          case SubscriptionStatus.paused:
            cardColor = Colors.blue;
            icon = Icons.pause_circle;
            break;
          default:
            cardColor = const Color(0xFF70A1C0);
            icon = Icons.card_membership;
        }
      }
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cardColor,
            cardColor.withValues(alpha: 0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: 24,
              ),
              SizedBox(width: 3.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUpgradeSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Upgrade Options',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 1.5.h),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.amber.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.star,
                    color: Colors.amber,
                    size: 24,
                  ),
                  SizedBox(width: 2.w),
                  Text(
                    'Upgrade to Lifetime',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 1.h),
              Text(
                'Pay once, enjoy forever. No more monthly bills!',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: 2.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _upgradeToLifetime,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 1.5.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Upgrade to Lifetime',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 3.h),
      ],
    );
  }

  Widget _buildManageSection(ThemeData theme, SubscriptionData data) {
    final status = data.status;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Subscription Management',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 1.5.h),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.shadow.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildManageItem(
                icon: Platform.isIOS ? 'store' : 'google_play',
                title: 'Manage via ${Platform.isIOS ? 'App Store' : 'Google Play'}',
                subtitle: 'Cancel, change payment method, or view history',
                onTap: _openNativeSubscriptionManagement,
              ),
              if (status == SubscriptionStatus.active) ...[
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  indent: 16.w,
                ),
                _buildManageItem(
                  icon: 'cancel',
                  title: 'Cancel Subscription',
                  subtitle: data.expiresAt != null 
                      ? 'Keep access until ${_formatDate(data.expiresAt!)}'
                      : 'Cancel your subscription',
                  onTap: () => _showCancelConfirmation(data.expiresAt),
                  textColor: Colors.red,
                ),
              ],
              if (data.canResubscribe()) ...[
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  indent: 16.w,
                ),
                _buildManageItem(
                  icon: 'refresh',
                  title: 'Resubscribe',
                  subtitle: 'Restart your monthly subscription',
                  onTap: _resubscribe,
                  textColor: const Color(0xFF70A1C0),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildManageItem({
    required String icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? textColor,
  }) {
    final theme = AppTheme.lightTheme;
    
    return ListTile(
      leading: CustomIconWidget(
        iconName: icon,
        color: textColor ?? theme.colorScheme.onSurface,
        size: 24,
      ),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }

  // Commented out until help website is ready
  /*
  Widget _buildHelpSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Need Help?',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 1.5.h),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.shadow.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildManageItem(
                icon: 'help',
                title: 'Subscription FAQ',
                subtitle: 'Common questions and answers',
                onTap: _openSubscriptionFAQ,
              ),
              Divider(
                height: 1,
                thickness: 0.5,
                color: theme.colorScheme.outline.withValues(alpha: 0.2),
                indent: 16.w,
              ),
              _buildManageItem(
                icon: 'contact_support',
                title: 'Contact Support',
                subtitle: 'Get help with billing issues',
                onTap: _contactSupport,
              ),
            ],
          ),
        ),
      ],
    );
  }
  */

  String _formatDate(DateTime? date) {
    if (date == null) return 'Unknown';
    return '${date.month}/${date.day}/${date.year}';
  }

  Future<void> _upgradeToLifetime() async {
    // Launch the paywall/purchase flow for lifetime upgrade
    Navigator.pushNamed(context, AppRoutes.paywall);
  }

  Future<void> _openNativeSubscriptionManagement() async {
    setState(() => _isLoading = true);
    
    try {
      String url;
      if (Platform.isIOS) {
        // Deep link to App Store subscription management
        url = 'https://apps.apple.com/account/subscriptions';
      } else {
        // Deep link to Google Play subscription management
        url = 'https://play.google.com/store/account/subscriptions';
      }
      
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showErrorSnackBar('Could not open subscription management');
      }
    } catch (e) {
      _showErrorSnackBar('Error opening subscription management: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showCancelConfirmation(DateTime? nextBilling) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber, color: Colors.orange),
            SizedBox(width: 2.w),
            Text('Cancel Subscription?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to cancel your subscription?'),
            SizedBox(height: 2.h),
            Container(
              padding: EdgeInsets.all(3.w),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.orange.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What happens next:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 1.h),
                  Text('• You\'ll keep premium access until ${_formatDate(nextBilling)}'),
                  Text('• No refund for the current billing period'),
                  Text('• You can resubscribe anytime'),
                  Text('• Your data will be preserved'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Keep Subscription'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _openNativeSubscriptionManagement();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text('Cancel via ${Platform.isIOS ? 'App Store' : 'Google Play'}'),
          ),
        ],
      ),
    );
  }

  Future<void> _resubscribe() async {
    // Navigate to paywall to restart subscription
    Navigator.pushNamed(context, AppRoutes.paywall);
  }

  // Commented out until help website is ready
  /*
  void _openSubscriptionFAQ() {
    // In real app, open FAQ page or external URL
    _showInfoSnackBar('Opening subscription FAQ...');
  }

  void _contactSupport() {
    // In real app, open support chat or email
    _showInfoSnackBar('Opening support contact...');
  }
  */

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  // Commented out until help website is ready
  /*
  void _showInfoSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF70A1C0),
      ),
    );
  }
  */

  // Widget _buildLegalLinks(ThemeData theme) {
  //   return Column(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     children: [
  //       Text(
  //         'Legal',
  //         style: theme.textTheme.titleMedium?.copyWith(
  //           fontWeight: FontWeight.w600,
  //         ),
  //       ),
  //       SizedBox(height: 1.h),
  //       Container(
  //         decoration: BoxDecoration(
  //           color: theme.colorScheme.surface,
  //           borderRadius: BorderRadius.circular(12),
  //           boxShadow: [
  //             BoxShadow(
  //               color: theme.colorScheme.shadow.withValues(alpha: 0.05),
  //               blurRadius: 4,
  //               offset: const Offset(0, 1),
  //             ),
  //           ],
  //         ),
  //         child: Column(
  //           children: [
  //             _buildManageItem(
  //               icon: 'description',
  //               title: 'Terms of Use (EULA)',
  //               subtitle: 'Apple Standard EULA',
  //               onTap: () async {
  //                 final uri = Uri.parse('https://www.apple.com/legal/internet-services/itunes/dev/stdeula/');
  //                 if (await canLaunchUrl(uri)) {
  //                   await launchUrl(uri, mode: LaunchMode.externalApplication);
  //                 }
  //               },
  //             ),
  //           ],
  //         ),
  //       ),
  //     ],
  //   );
  // }
}
