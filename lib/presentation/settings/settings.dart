import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_export.dart';
import '../common/premium_upgrade_dialog.dart';
import './widgets/settings_item_widget.dart';
import './widgets/settings_section_widget.dart';
import './widgets/user_profile_widget.dart';
import './widgets/manage_subscription_widget.dart';
import './widgets/data_clearing_summary_widget.dart';
import './widgets/data_operation_confirmation_dialog.dart';
import './widgets/data_operation_progress_dialog.dart';
import '../../core/services/data_management_service.dart';

class Settings extends StatefulWidget {
  const Settings({Key? key}) : super(key: key);

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  bool biometricEnabled = true;
  bool paymentReminders = true;
  bool budgetAlerts = true;
  bool securityNotifications = true;
  bool autoBackup = false;
  String selectedCurrency = 'USD (\$)';
  String selectedDateFormat = 'MM/DD/YYYY';
  String autoLockTimer = '5 minutes';
  
  // Overlay banner for foreground messages
  OverlayEntry? _bannerEntry;
  Timer? _bannerTimer;
  
  // Theme service instance
  final ThemeService _themeService = ThemeService();

  Map<String, dynamic> userData = {
    "id": null,
    "name": "Guest User",
    "email": "Not signed in",
    "avatar": "default", // Start with default avatar
    "accountStatus": "Standard Member",
    "lastBackup": "Never",
    "appVersion": "2.2.1"
  };

  final List<Map<String, dynamic>> mockUserData = [
    {
      "id": 1,
      "name": "John Anderson",
      "email": "john.anderson@email.com",
      "avatar":
          "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150&h=150&fit=crop&crop=face",
      "accountStatus": "Premium Member",
      "lastBackup": "2024-01-15 14:30:00",
      "appVersion": "2.2.1"
    }
  ];

  // Simple login state check
  bool get _isUserLoggedIn {
    final userId = userData['id'];
    final email = userData['email'] as String? ?? '';
    final name = userData['name'] as String? ?? '';
    return userId != null && email != 'Not signed in' && name != 'Guest User';
  }

  void _handlePasswordTap() {
    if (!_isUserLoggedIn) {
      _showLoginRequiredDialog();
      return;
    }
    _showChangePasswordDialog();
  }

  void _showLoginRequiredDialog() {
    showDialog(
      context: context,
      builder: (context) => const AlertDialog(
        title: Text('Login Required'),
        content: Text('You must be signed in to use this feature.'),
      ),
    );
  }

  Future<Map<String, dynamic>?> _handleProfileUpdate(Map<String, dynamic> updatedUserData) async {
    final opId = DateTime.now().millisecondsSinceEpoch.toString();
    debugPrint('[$opId] _handleProfileUpdate START for user: ${updatedUserData['id']}');

    try {
      // Optimistic update: Update UI immediately for better UX
      if (mounted) {
        setState(() {
          userData = updatedUserData;
        });
        debugPrint('[$opId] ✅ Optimistic UI update applied');
      }

      // Persist to backend and await confirmation
      final canonicalUserData = await AuthService.updateProfile(updatedUserData);
      
      if (canonicalUserData != null) {
        debugPrint('[$opId] ✅ Backend save SUCCESS - received canonical data');
        
        // Update UI with canonical data from backend (if different)
        if (mounted) {
          setState(() {
            userData = canonicalUserData;
          });
        }
        
        _showTopSuccess('Profile updated');
        return canonicalUserData;
      } else {
        debugPrint('[$opId] ❌ Backend returned null - treating as failure');
        _showTopError('Failed to save profile changes.');
        
        // Revert optimistic update on failure
        if (mounted) {
          setState(() {
            userData = updatedUserData; // Keep the update since local save succeeded
          });
        }
        return null;
      }
    } catch (e, st) {
      debugPrint('[$opId] ❌ _handleProfileUpdate FAILED: $e\n$st');
      _showTopError('Error saving profile: $e');
      
      // Don't revert UI on error - local cache still has the update
      // User can retry the save operation
      
      // Rethrow so dialog can show specific error
      rethrow;
    }
  }

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  // Check login status and update user data accordingly
  Future<void> _checkLoginStatus() async {
    try {
      final isLoggedIn = await AuthService.isLoggedIn();
      if (isLoggedIn) {
        final currentUser = await AuthService.getCurrentUser();
        if (currentUser != null) {
          setState(() {
            userData = currentUser;
          });
        }
      }
      // If not logged in, userData remains as the default logged-out state
    } catch (e) {
      print('Error checking login status: $e');
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
            color: AppTheme.lightTheme.colorScheme.onPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Color(0xFF70A1C0),
        elevation: 2,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: CustomIconWidget(
            iconName: 'arrow_back',
            color: AppTheme.lightTheme.colorScheme.onPrimary,
            size: 24,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _showSearchDialog(),
            icon: CustomIconWidget(
              iconName: 'search',
              color: AppTheme.lightTheme.colorScheme.onPrimary,
              size: 24,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              SizedBox(height: 2.h),
              UserProfileWidget(
                userData: userData,
                onProfileUpdated: _handleProfileUpdate,
              ),
              SizedBox(height: 3.h),
              _buildSecuritySection(),
              SizedBox(height: 2.h),
              _buildNotificationsSection(),
              SizedBox(height: 2.h),
              _buildDataManagementSection(),
              SizedBox(height: 2.h),
              // _buildPreferencesSection(), // Temporarily disabled - theme switching not working
              SizedBox(height: 2.h),
              _buildReferralSection(),
              SizedBox(height: 2.h),
              _buildSupportSection(),
              SizedBox(height: 2.h),
              const ManageSubscriptionWidget(),
              SizedBox(height: 2.h),
              // _buildFirebaseTestSection(),
              SizedBox(height: 3.h),
              _buildFooter(),
              SizedBox(height: 4.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSecuritySection() {
    return SettingsSectionWidget(
      title: 'Security',
      children: [
        // SettingsItemWidget(
        //   icon: 'fingerprint',
        //   title: 'Biometric Authentication',
        //   subtitle: biometricEnabled ? 'Face ID enabled' : 'Disabled',
        //   trailing: Switch(
        //     value: biometricEnabled,
        //     onChanged: (value) {
        //       setState(() {
        //         biometricEnabled = value;
        //       });
        //       _showBiometricDialog(value);
        //     },
        //     activeColor: AppTheme.getSuccessColor(),
        //   ),
        // ),
        SettingsItemWidget(
          icon: 'password',
          title: 'Password',
          subtitle: _isUserLoggedIn ? 'Last changed 45 days ago' : 'Sign in to change password',
          onTap: _handlePasswordTap,
          isDisabled: !_isUserLoggedIn,
        ),
        SettingsItemWidget(
          icon: 'login',
          title: _isUserLoggedIn ? 'Already Signed In' : 'Log In / Sign Up',
          subtitle: _isUserLoggedIn 
            ? 'You are currently signed in as ${userData['name']}'
            : 'Sign in to your account or create a new one',
          onTap: _isUserLoggedIn ? null : () => _showLoginDialog(),
          isDisabled: _isUserLoggedIn,
        ),
        if (_isUserLoggedIn)
        ValueListenableBuilder<bool>(
          valueListenable: EntitlementsService.instance.isPremium,
          builder: (context, isPremium, _) {
            return SettingsItemWidget(
              icon: isPremium ? 'star' : 'star_outline',
              title: 'Premium Status',
              subtitle: isPremium ? 'Premium Member - All features unlocked' : 'Standard Member - Upgrade to unlock premium features',
              onTap: isPremium ? null : () async {
                // Show pre-paywall modal
                await showPremiumUpgradeDialog(context, returnRoute: AppRoutes.settings);
              },
              trailing: isPremium 
                ? Icon(Icons.check_circle, color: AppTheme.getSuccessColor(), size: 20)
                : Icon(Icons.lock, color: Colors.orange, size: 20),
            );
          },
        ),
        if (_isUserLoggedIn)
        SettingsItemWidget(
          icon: 'logout',
          title: 'Log Out',
          subtitle: 'Sign out of your account',
          onTap: () => _showLogoutDialog(),
        ),
        // Dev toggle premium temporarily disabled to test real purchase flow
        // if (!bool.fromEnvironment('dart.vm.product'))
        // SettingsItemWidget(
        //   icon: 'star',
        //   title: 'Dev: Toggle Premium',
        //   subtitle: EntitlementsService.instance.isPremium.value ? 'Premium ON' : 'Premium OFF',
        //   onTap: () {
        //     final current = EntitlementsService.instance.isPremium.value;
        //     EntitlementsService.instance.setDebugPremium(!current);
        //     _showTopSuccess(!current ? 'Premium enabled (debug)' : 'Premium disabled (debug)');
        //     setState(() {});
        //   },
        // ),
        if (!bool.fromEnvironment('dart.vm.product'))
        SettingsItemWidget(
          icon: 'bug_report',
          title: 'Dev: Debug Premium Status',
          subtitle: 'Check current premium status',
          onTap: () {
            EntitlementsService.instance.debugPremiumStatus();
            _showTopSuccess('Check console for premium status debug info');
          },
        ),
        // SettingsItemWidget(
        //   icon: 'lock',
        //   title: 'Change PIN',
        //   subtitle: 'Last changed 30 days ago',
        //   onTap: () => _showChangePinDialog(),
        // ),
        // SettingsItemWidget(
        //   icon: 'timer',
        //   title: 'Auto-Lock Timer',
        //   subtitle: autoLockTimer,
        //   onTap: () => _showAutoLockDialog(),
        // ),
        // SettingsItemWidget(
        //   icon: 'security',
        //   title: 'Security Audit',
        //   subtitle: 'Review security settings',
        //   onTap: () => _showSecurityAuditDialog(),
        // ),
      ],
    );
  }

  Widget _buildNotificationsSection() {
    return SettingsSectionWidget(
      title: 'Notifications',
      children: [
        // SettingsItemWidget(
        //   icon: 'notifications',
        //   title: 'Payment Reminders',
        //   subtitle: paymentReminders ? 'Enabled' : 'Disabled',
        //   trailing: Switch(
        //     value: paymentReminders,
        //     onChanged: (value) {
        //       setState(() {
        //         paymentReminders = value;
        //       });
        //     },
        //     activeColor: AppTheme.getSuccessColor(),
        //   ),
        // ),
        // SettingsItemWidget(
        //   icon: 'trending_up',
        //   title: 'Budget Alerts',
        //   subtitle: budgetAlerts ? 'Enabled' : 'Disabled',
        //   trailing: Switch(
        //     value: budgetAlerts,
        //     onChanged: (value) {
        //       setState(() {
        //         budgetAlerts = value;
        //       });
        //     },
        //     activeColor: AppTheme.getSuccessColor(),
        //   ),
        // ),
        // SettingsItemWidget(
        //   icon: 'shield',
        //   title: 'Security Notifications',
        //   subtitle: securityNotifications ? 'Enabled' : 'Disabled',
        //   trailing: Switch(
        //     value: securityNotifications,
        //     onChanged: (value) {
        //       setState(() {
        //       securityNotifications = value;
        //       });
        //     },
        //     activeColor: AppTheme.getSuccessColor(),
        //   ),
        // ),
        // SettingsItemWidget(
        //   icon: 'notifications_active',
        //   title: 'Test Notification',
        //   subtitle: 'Send a test notification',
        //   onTap: () => _sendTestNotification(),
        // ),
      ],
    );
  }

  Widget _buildDataManagementSection() {
    return SettingsSectionWidget(
      title: 'Data Management',
      children: [
        // SettingsItemWidget(
        //   icon: 'cloud_sync',
        //   title: 'Backup & Sync',
        //   subtitle: autoBackup ? 'Auto-backup enabled' : 'Manual backup only',
        //   trailing: Switch(
        //     value: autoBackup,
        //     onChanged: (value) {
        //       setState(() {
        //         autoBackup = value;
        //       });
        //     },
        //     activeColor: AppTheme.getSuccessColor(),
        //   ),
        // ),
        // SettingsItemWidget(
        //   icon: 'download',
        //   title: 'Export Data',
        //   subtitle: 'Download your financial data',
        //   onTap: () => _showExportDialog(),
        // ),
        // SettingsItemWidget(
        //   icon: 'cached',
        //   title: 'Clear Cache',
        //   subtitle: 'Free up storage space',
        //   onTap: () => _showClearCacheDialog(),
        // ),
        
        // Enhanced Data Clearing Summary Widget (for logged-in users)
        if (_isUserLoggedIn) ...[
          DataClearingSummaryWidget(
            onLearnMore: () => _showDataClearingInfoDialog(),
            onClearData: () => _showEnhancedClearAllDataDialog(),
          ),
          SizedBox(height: 2.h),
        ],
        

        SettingsItemWidget(
          icon: 'person_remove',
          title: 'Delete Account',
          subtitle: _isUserLoggedIn ? 'Permanently delete your account' : 'Sign in to delete account',
          onTap: _isUserLoggedIn ? () => _showEnhancedDeleteAccountDialog() : null,
          isDestructive: true,
          isDisabled: !_isUserLoggedIn,
        ),
      ],
    );
  }

  Widget _buildPreferencesSection() {
    return SettingsSectionWidget(
      title: 'Preferences',
      children: [
        // SettingsItemWidget(
        //   icon: 'attach_money',
        //   title: 'Currency Format',
        //   subtitle: selectedCurrency,
        //   onTap: () => _showCurrencyDialog(),
        // ),
        // SettingsItemWidget(
        //   icon: 'date_range',
        //   title: 'Date Format',
        //   subtitle: selectedDateFormat,
        //   onTap: () => _showDateFormatDialog(),
        // ),
        ListenableBuilder(
          listenable: _themeService,
          builder: (context, child) {
            return SettingsItemWidget(
              icon: 'palette',
              title: 'Theme',
              subtitle: _themeService.themeModeString,
              onTap: () => _showThemeDialog(),
            );
          },
        ),
        // SettingsItemWidget(
        //   icon: 'language',
        //   title: 'Language',
        //   subtitle: 'English (US)',
        //   onTap: () => _showLanguageDialog(),
        // ),
      ],
    );
  }

  Widget _buildReferralSection() {
    return SettingsSectionWidget(
      title: 'Earn Rewards',
      children: [
        ValueListenableBuilder<ReferralProgress?>(
          valueListenable: ReferralService.instance.referralProgress,
          builder: (context, progress, child) {
            final completedReferrals = progress?.totalSuccessfulReferrals ?? 0;
            final targetReferrals = progress?.targetReferrals ?? 3;
            final hasEarnedReward = progress?.hasEarnedReward ?? false;
            
            return SettingsItemWidget(
              icon: 'people',
              title: 'Refer Friends',
              subtitle: hasEarnedReward 
                  ? '✅ Reward earned! Premium unlocked'
                  : '$completedReferrals/$targetReferrals friends referred - Get Premium free!',
              trailing: hasEarnedReward 
                  ? Container(
                      padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Earned',
                        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : Container(
                      padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFF70A1C0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${targetReferrals - completedReferrals} left',
                        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
              onTap: () => Navigator.pushNamed(context, AppRoutes.referral),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSupportSection() {
    return SettingsSectionWidget(
      title: 'Support',
      children: [
        // SettingsItemWidget(
        //   icon: 'help',
        //   title: 'Help Center',
        //   subtitle: 'FAQs and tutorials',
        //   onTap: () => _openHelpCenter(),
        // ),
        SettingsItemWidget(
          icon: 'contact_support',
          title: 'Contact Support',
          subtitle: 'Get help from our team',
          onTap: () => _contactSupport(),
        ),
        SettingsItemWidget(
          icon: 'feedback',
          title: 'Send Feedback',
          subtitle: 'Help us improve the app',
          onTap: () => _sendFeedback(),
        ),
        SettingsItemWidget(
          icon: 'star_rate',
          title: 'Rate App',
          subtitle: 'Rate us on the App Store',
          onTap: () => _rateApp(),
        ),
      ],
    );
  }

  // Widget _buildFirebaseTestSection() {
  //   return SettingsSectionWidget(
  //     title: 'Developer Tools',
  //     children: [
  //       SettingsItemWidget(
  //         icon: 'science',
  //         title: 'Firebase Test Suite',
  //         subtitle: 'Test Firebase data flow & connectivity',
  //         onTap: () => Navigator.pushNamed(context, AppRoutes.firebaseTest),
  //       ),
  //     ],
  //   );
  // }

  Widget _buildFooter() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'App Version',
                style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                userData['appVersion'] as String,
                style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          SizedBox(height: 2.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(
                onPressed: () => _openPrivacyPolicy(),
                child: Text(
                  'Privacy Policy',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.primary,
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 16,
                color: AppTheme.lightTheme.colorScheme.outline
                    .withValues(alpha: 0.3),
              ),
              TextButton(
                onPressed: () => _openTermsOfService(),
                child: Text(
                  'Terms of Service',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 1.h),
          Center(
            child: TextButton(
              onPressed: () => _openAppleEula(),
              child: Text(
                'Terms of Use (EULA)',
                style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.lightTheme.colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSearchDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Search Settings'),
        content: TextField(
          decoration: InputDecoration(
            hintText: 'Search for settings...',
            prefixIcon: CustomIconWidget(
              iconName: 'search',
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              size: 20,
            ),
          ),
          onChanged: (value) {
            // Implement search functionality
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showBiometricDialog(bool enabled) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(enabled ? 'Biometric Enabled' : 'Biometric Disabled'),
        content: Text(
          enabled
              ? 'Biometric authentication has been enabled for secure access.'
              : 'Biometric authentication has been disabled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showChangePinDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Change PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(
                labelText: 'Current PIN',
                hintText: 'Enter current PIN',
              ),
              obscureText: true,
              keyboardType: TextInputType.number,
            ),
            SizedBox(height: 2.h),
            TextField(
              decoration: InputDecoration(
                labelText: 'New PIN',
                hintText: 'Enter new PIN',
              ),
              obscureText: true,
              keyboardType: TextInputType.number,
            ),
            SizedBox(height: 2.h),
            TextField(
              decoration: InputDecoration(
                labelText: 'Confirm PIN',
                hintText: 'Confirm new PIN',
              ),
              obscureText: true,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('PIN changed successfully')),
              );
            },
            child: Text('Change PIN'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    final TextEditingController currentPasswordController = TextEditingController();
    final TextEditingController newPasswordController = TextEditingController();
    final TextEditingController confirmPasswordController = TextEditingController();
    
    bool hasNewPasswordError = false;
    bool hasConfirmPasswordError = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
        insetPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        title: Row(
          children: [
            Icon(
              Icons.password,
              color: AppTheme.lightTheme.colorScheme.primary,
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text('Change Password'),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPasswordController,
                decoration: InputDecoration(
                  labelText: 'Current Password',
                  hintText: 'Enter your current password',
                  prefixIcon: Icon(
                    Icons.lock_outline,
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                obscureText: true,
                keyboardType: TextInputType.visiblePassword,
              ),
              SizedBox(height: 2.h),
              TextField(
                controller: newPasswordController,
                decoration: InputDecoration(
                  labelText: 'New Password',
                  hintText: 'Enter new password',
                  prefixIcon: Icon(
                    Icons.lock,
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: hasNewPasswordError 
                          ? AppTheme.getErrorColor() 
                          : AppTheme.lightTheme.colorScheme.outline,
                      width: hasNewPasswordError ? 2.0 : 1.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: hasNewPasswordError 
                          ? AppTheme.getErrorColor() 
                          : AppTheme.lightTheme.colorScheme.outline,
                      width: hasNewPasswordError ? 2.0 : 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: hasNewPasswordError 
                          ? AppTheme.getErrorColor() 
                          : AppTheme.lightTheme.colorScheme.primary,
                      width: 2.0,
                    ),
                  ),
                ),
                obscureText: true,
                keyboardType: TextInputType.visiblePassword,
                onChanged: (value) {
                  if (hasNewPasswordError) {
                    setDialogState(() {
                      hasNewPasswordError = false;
                    });
                  }
                },
              ),
              SizedBox(height: 2.h),
              TextField(
                controller: confirmPasswordController,
                decoration: InputDecoration(
                  labelText: 'Confirm New Password',
                  hintText: 'Confirm new password',
                  prefixIcon: Icon(
                    Icons.lock_reset,
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: hasConfirmPasswordError 
                          ? AppTheme.getErrorColor() 
                          : AppTheme.lightTheme.colorScheme.outline,
                      width: hasConfirmPasswordError ? 2.0 : 1.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: hasConfirmPasswordError 
                          ? AppTheme.getErrorColor() 
                          : AppTheme.lightTheme.colorScheme.outline,
                      width: hasConfirmPasswordError ? 2.0 : 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: hasConfirmPasswordError 
                          ? AppTheme.getErrorColor() 
                          : AppTheme.lightTheme.colorScheme.primary,
                      width: 2.0,
                    ),
                  ),
                ),
                obscureText: true,
                keyboardType: TextInputType.visiblePassword,
                onChanged: (value) {
                  if (hasConfirmPasswordError) {
                    setDialogState(() {
                      hasConfirmPasswordError = false;
                    });
                  }
                },
              ),
              SizedBox(height: 2.h),
              Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: AppTheme.lightTheme.colorScheme.primary,
                      size: 20,
                    ),
                    SizedBox(width: 2.w),
                    Expanded(
                      child: Text(
                        'Password must be at least 8 characters long and contain letters, numbers, and special characters.',
                        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              // Validate inputs
              if (currentPasswordController.text.isEmpty) {
                _showTopError('Please enter your current password');
                return;
              }
              
              if (newPasswordController.text.isEmpty) {
                _showTopError('Please enter a new password');
                PasswordFunctions.flashErrorFlag(
                  setFlag: (v) => setDialogState(() { hasNewPasswordError = v; }),
                );
                return;
              }
              
              if (!PasswordFunctions.isValidPassword(newPasswordController.text)) {
                _showTopError(PasswordFunctions.getPasswordRequirementsText());
                PasswordFunctions.flashErrorFlag(
                  setFlag: (v) => setDialogState(() { hasNewPasswordError = v; }),
                );
                return;
              }
              
              if (newPasswordController.text != confirmPasswordController.text) {
                _showTopError('New passwords do not match');
                PasswordFunctions.flashErrorFlag(
                  setFlag: (v) => setDialogState(() { hasNewPasswordError = v; }),
                );
                PasswordFunctions.flashErrorFlag(
                  setFlag: (v) => setDialogState(() { hasConfirmPasswordError = v; }),
                );
                return;
              }
              
              // Implement actual password change logic
              _changePassword(
                currentPasswordController.text,
                newPasswordController.text,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.lightTheme.colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            child: Text('Change Password'),
          ),
        ],
      ),
      ),
    );
  }

  void _showAutoLockDialog() {
    final List<String> options = [
      '1 minute',
      '5 minutes',
      '15 minutes',
      '30 minutes',
      'Never'
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Auto-Lock Timer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: options
              .map((option) => RadioListTile<String>(
                    title: Text(option),
                    value: option,
                    groupValue: autoLockTimer,
                    onChanged: (value) {
                      setState(() {
                        autoLockTimer = value!;
                      });
                      Navigator.pop(context);
                    },
                  ))
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showSecurityAuditDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Security Audit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAuditItem('Biometric Authentication', biometricEnabled),
            _buildAuditItem('PIN Protection', true),
            _buildAuditItem('Auto-Lock', autoLockTimer != 'Never'),
            _buildAuditItem('Security Notifications', securityNotifications),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildAuditItem(String title, bool isSecure) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 0.5.h),
      child: Row(
        children: [
          CustomIconWidget(
            iconName: isSecure ? 'check_circle' : 'warning',
            color: isSecure
                ? AppTheme.getSuccessColor()
                : AppTheme.getWarningColor(),
            size: 20,
          ),
          SizedBox(width: 2.w),
          Expanded(
            child: Text(
              title,
              style: AppTheme.lightTheme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  void _sendTestNotification() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Test notification sent!'),
        backgroundColor: AppTheme.getSuccessColor(),
      ),
    );
  }

  void _showExportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Export Data'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: CustomIconWidget(
                iconName: 'description',
                color: AppTheme.lightTheme.colorScheme.primary,
                size: 24,
              ),
              title: Text('Export as PDF'),
              subtitle: Text('Financial reports and summaries'),
              onTap: () {
                Navigator.pop(context);
                _exportAsPDF();
              },
            ),
            ListTile(
              leading: CustomIconWidget(
                iconName: 'table_chart',
                color: AppTheme.lightTheme.colorScheme.primary,
                size: 24,
              ),
              title: Text('Export as CSV'),
              subtitle: Text('Raw transaction data'),
              onTap: () {
                Navigator.pop(context);
                _exportAsCSV();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showClearCacheDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Clear Cache'),
        content: Text(
            'This will clear temporary files and free up storage space. Your data will not be affected.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Cache cleared successfully')),
              );
            },
            child: Text('Clear Cache'),
          ),
        ],
      ),
    );
  }

  void _showClearAllDataDialog() {
    final TextEditingController passwordController = TextEditingController();
    final TextEditingController confirmTextController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        title: Row(
          children: [
            Icon(
              Icons.delete_forever,
              color: AppTheme.getErrorColor(),
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text(
              'Clear All Data',
              style: TextStyle(color: AppTheme.getErrorColor()),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.all(3.w),
                  decoration: BoxDecoration(
                    color: AppTheme.getErrorColor().withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.getErrorColor().withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppTheme.getErrorColor(),
                        size: 20,
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                          'This will permanently delete all your credit cards, loans, and bank accounts. Your user account will remain but will be reset to Standard Member. This action cannot be undone.',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.getErrorColor(),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 3.h),
                TextField(
                  controller: passwordController,
                  decoration: InputDecoration(
                    labelText: 'Enter your password',
                    hintText: 'Password',
                    prefixIcon: Icon(
                      Icons.lock_outline,
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                ),
                SizedBox(height: 2.h),
                TextField(
                  controller: confirmTextController,
                  decoration: InputDecoration(
                    labelText: 'Type "CLEAR" to confirm',
                    hintText: 'CLEAR',
                    prefixIcon: Icon(
                      Icons.delete_forever,
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  keyboardType: TextInputType.text,
                ),
                SizedBox(height: 2.h),
                Container(
                  padding: EdgeInsets.all(3.w),
                  decoration: BoxDecoration(
                    color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppTheme.lightTheme.colorScheme.primary,
                        size: 20,
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                          'This will remove all credit cards, loans, and bank accounts. Your user profile will be reset to Standard Member status. You will need to re-enter all financial information.',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              // Validate inputs
              if (passwordController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Please enter your password'),
                    backgroundColor: AppTheme.getErrorColor(),
                  ),
                );
                return;
              }
              
              if (confirmTextController.text != 'CLEAR') {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Please type "CLEAR" to confirm'),
                    backgroundColor: AppTheme.getErrorColor(),
                  ),
                );
                return;
              }
              
              // Verify password and clear data
              _clearAllData(passwordController.text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.getErrorColor(),
              foregroundColor: Colors.white,
            ),
            child: Text('Clear All Data'),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog() {
    final TextEditingController passwordController = TextEditingController();
    final TextEditingController confirmTextController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        title: Row(
          children: [
            Icon(
              Icons.person_remove,
              color: AppTheme.getErrorColor(),
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text(
              'Delete Account',
              style: TextStyle(color: AppTheme.getErrorColor()),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.all(3.w),
                  decoration: BoxDecoration(
                    color: AppTheme.getErrorColor().withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.getErrorColor().withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppTheme.getErrorColor(),
                        size: 20,
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                          'This will permanently delete your account, all financial data, and log you out. You will need to create a new account to use the app again. This action cannot be undone.',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.getErrorColor(),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 3.h),
                TextField(
                  controller: passwordController,
                  decoration: InputDecoration(
                    labelText: 'Enter your password',
                    hintText: 'Password',
                    prefixIcon: Icon(
                      Icons.lock_outline,
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                ),
                SizedBox(height: 2.h),
                TextField(
                  controller: confirmTextController,
                  decoration: InputDecoration(
                    labelText: 'Type "DELETE" to confirm',
                    hintText: 'DELETE',
                    prefixIcon: Icon(
                      Icons.delete_forever,
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  keyboardType: TextInputType.text,
                ),
                SizedBox(height: 2.h),
                Container(
                  padding: EdgeInsets.all(3.w),
                  decoration: BoxDecoration(
                    color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppTheme.lightTheme.colorScheme.primary,
                        size: 20,
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                          'This will remove your user account, all financial data, and sign you out completely. You will need to register again to use the app.',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              // Validate inputs
              if (passwordController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Please enter your password'),
                    backgroundColor: AppTheme.getErrorColor(),
                  ),
                );
                return;
              }
              
              if (confirmTextController.text != 'DELETE') {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Please type "DELETE" to confirm'),
                    backgroundColor: AppTheme.getErrorColor(),
                  ),
                );
                return;
              }
              
              // Verify password and delete account
              _deleteAccount(passwordController.text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.getErrorColor(),
              foregroundColor: Colors.white,
            ),
            child: Text('Delete Account'),
          ),
        ],
      ),
    );
  }

  void _showCurrencyDialog() {
    final List<String> currencies = [
      'USD (\$)',
      'EUR (€)',
      'GBP (£)',
      'JPY (¥)',
      'CAD (C\$)'
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Currency Format'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: currencies
              .map((currency) => RadioListTile<String>(
                    title: Text(currency),
                    value: currency,
                    groupValue: selectedCurrency,
                    onChanged: (value) {
                      setState(() {
                        selectedCurrency = value!;
                      });
                      Navigator.pop(context);
                    },
                  ))
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showDateFormatDialog() {
    final List<String> formats = [
      'MM/DD/YYYY',
      'DD/MM/YYYY',
      'YYYY-MM-DD',
      'DD-MM-YYYY'
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Date Format'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: formats
              .map((format) => RadioListTile<String>(
                    title: Text(format),
                    value: format,
                    groupValue: selectedDateFormat,
                    onChanged: (value) {
                      setState(() {
                        selectedDateFormat = value!;
                      });
                      Navigator.pop(context);
                    },
                  ))
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showThemeDialog() {
    final List<String> themes = ['Light', 'Dark', 'System'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Theme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: themes
              .map((theme) => RadioListTile<String>(
                    title: Text(theme),
                    value: theme,
                    groupValue: _themeService.themeModeString,
                    onChanged: (value) async {
                      if (value != null) {
                        print('Settings: User selected theme: $value');
                        await _themeService.setThemeModeFromString(value);
                        print('Settings: Theme change completed');
                        // Small delay to ensure theme change is processed
                        await Future.delayed(Duration(milliseconds: 100));
                        Navigator.pop(context);
                        
                        // Show success message
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Theme changed to $value'),
                            backgroundColor: AppTheme.getSuccessColor(),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                  ))
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Language'),
        content: Text(
            'Currently only English (US) is supported. More languages coming soon!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _exportAsPDF() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Exporting data as PDF...')),
    );
  }

  void _exportAsCSV() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Exporting data as CSV...')),
    );
  }

  void _openHelpCenter() async {
    try {
      final Uri url = Uri.parse('https://beyondconfidentlabs.com/?page_id=1184');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open Help Center: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _contactSupport() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.support_agent,
              color: AppTheme.lightTheme.colorScheme.primary,
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text('Contact Support'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Choose how you would like to contact our support team:',
              style: AppTheme.lightTheme.textTheme.bodyMedium,
            ),
            SizedBox(height: 3.h),
            ListTile(
              leading: Container(
                padding: EdgeInsets.all(2.w),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.sms,
                  color: AppTheme.lightTheme.colorScheme.primary,
                  size: 20,
                ),
              ),
              title: Text('Send SMS'),
              subtitle: Text('Text us at (619) 722-5051'),
              onTap: () {
                Navigator.pop(context);
                _contactSupportSMS();
              },
            ),
            SizedBox(height: 1.h),
            ListTile(
              leading: Container(
                padding: EdgeInsets.all(2.w),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.email,
                  color: AppTheme.lightTheme.colorScheme.primary,
                  size: 20,
                ),
              ),
              title: Text('Send Email'),
              subtitle: Text('Email us at support@prosperpro.com'),
              onTap: () {
                Navigator.pop(context);
                _contactSupportEmail();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _contactSupportSMS() async {
    try {
      final String phoneNumber = '6197225051'; // Remove formatting for SMS
      final String message = 'Hey I am having some issue with';
      final Uri smsUri = Uri.parse('sms:$phoneNumber?body=${Uri.encodeComponent(message)}');
      
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
      } else {
        // Fallback: try to open phone dialer
        final Uri phoneUri = Uri.parse('tel:$phoneNumber');
        if (await canLaunchUrl(phoneUri)) {
          await launchUrl(phoneUri);
        } else {
          throw 'Could not launch SMS or phone dialer';
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open messaging app: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _contactSupportEmail() async {
    try {
      final String email = 'support@prosperpro.com';
      final String subject = 'Support Request - Prosper Pro App';
      final String body = 'Hey I am having some issue with the Prosper Pro app.\n\nPlease provide details about your issue below:\n\n';
      
      final Uri emailUri = Uri.parse(
        'mailto:$email?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}'
      );
      
      if (await canLaunchUrl(emailUri)) {
        await launchUrl(emailUri);
      } else {
        throw 'Could not launch email app';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open email app: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _sendFeedback() async {
    try {
      final Uri url = Uri.parse('https://beyondconfidentlabs.com/?page_id=1184');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open feedback form: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _rateApp() async {
    try {
      final Uri url = Uri.parse('https://apps.apple.com/by/app/prosperpr0/id6752525814');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open App Store: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _openPrivacyPolicy() async {
    try {
      final Uri url = Uri.parse('https://beyondconfidentlabs.com/privacy-policy/');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open Privacy Policy: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _openTermsOfService() async {
    try {
      final Uri url = Uri.parse('https://beyondconfidentlabs.com/?page_id=1184');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open Terms of Service: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _openAppleEula() async {
    try {
      final Uri url = Uri.parse('https://www.apple.com/legal/internet-services/itunes/dev/stdeula/');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Cannot launch URL';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open EULA: $e'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }



  // Change password method
  Future<void> _changePassword(String currentPassword, String newPassword) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.lightTheme.colorScheme.primary,
              ),
              SizedBox(width: 3.w),
              Text('Changing password...'),
            ],
          ),
        ),
      );

      // Validate new password
      if (!PasswordFunctions.isValidPassword(newPassword)) {
        Navigator.pop(context); // Close loading dialog
        _showTopError(PasswordFunctions.getPasswordRequirementsText());
        return;
      }

      // Call AuthService to change password
      final success = await AuthService.changePassword(currentPassword, newPassword);
      
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close password change dialog

      if (success) {
        _showTopSuccess('Password changed successfully');
      } else {
        _showTopError('Failed to change password. Please check your current password and try again.');
      }
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close password change dialog
      
      _showTopError('An error occurred while changing password: $e');
    }
  }

  // Enhanced data clearing method using our new service
  Future<void> _showEnhancedClearAllDataDialog() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const DataOperationConfirmationDialog(),
    );

    if (result != null && result['confirmed'] == true) {
      final password = result['password'] as String;
      
      // Verify password first
      final passwordValid = await AuthService.verifyPassword(password);
      if (!passwordValid) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Invalid password. Please try again.'),
              backgroundColor: AppTheme.getErrorColor(),
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Show the progress dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const DataOperationProgressDialog(
            operationType: DataOperationType.clear,
          ),
        );
      }
    }
  }

  // Enhanced delete account method using our new service
  Future<void> _showEnhancedDeleteAccountDialog() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const DataOperationConfirmationDialog(
        operationType: DataOperationType.delete,
      ),
    );

    if (result != null && result['confirmed'] == true) {
      final password = result['password'] as String;
      
      // Verify password first
      final passwordValid = await AuthService.verifyPassword(password);
      if (!passwordValid) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Invalid password. Please try again.'),
              backgroundColor: AppTheme.getErrorColor(),
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Show the progress dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const DataOperationProgressDialog(
            operationType: DataOperationType.delete,
          ),
        );
      }
    }
  }

  // Reset UI state after data clearing
  Future<void> _resetUIStateAfterClearing() async {
    try {
      // Reset user data to default state
      setState(() {
        userData = {
          "id": userData["id"], // Keep the same user ID
          "name": userData["name"], // Keep the same name
          "email": userData["email"], // Keep the same email
          "avatar": "default", // Reset to default avatar
          "accountStatus": "Standard Member", // Reset to standard member
          "lastBackup": "Never", // Reset backup status
          "appVersion": "2.2.1"
        };
      });

      // Reset services
      try {
        await EntitlementsService.instance.resetOnLogout();
      } catch (_) {}
      
      try {
        await AccountStorageService.clearAllAccounts();
      } catch (_) {}
      
      try {
        await TransactionService.clearAllTransactions();
      } catch (_) {}

      // Update user data in AuthService
      await AuthService.updateProfile(userData);
      
    } catch (e) {
      debugPrint('Error resetting UI state: $e');
    }
  }

  // Clear all data method (legacy - kept for backward compatibility)
  Future<void> _clearAllData(String password) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.getErrorColor(),
              ),
              SizedBox(width: 3.w),
              Text('Clearing all data...'),
            ],
          ),
        ),
      );

      // Verify password
      final passwordValid = await AuthService.verifyPassword(password);
      
      if (!passwordValid) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Invalid password. Please try again.'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }

      // Clear all financial data using AccountStorageService
      await AccountStorageService.clearAllAccounts();
      
      // Reset user data to default state (but keep user logged in)
      setState(() {
        userData = {
          "id": userData["id"], // Keep the same user ID
          "name": userData["name"], // Keep the same name
          "email": userData["email"], // Keep the same email
          "avatar": "default", // Reset to default avatar
          "accountStatus": "Standard Member", // Reset to standard member
          "lastBackup": "Never", // Reset backup status
          "appVersion": "2.2.1"
        };
      });
      
      // Update user data in AuthService
      await AuthService.updateProfile(userData);
      
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close clear data dialog

      // Navigate back to dashboard to trigger refresh
      Navigator.pushNamedAndRemoveUntil(
        context, 
        '/dashboard', 
        (route) => false
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('All financial data cleared successfully. App reset to default state.'),
          backgroundColor: AppTheme.getErrorColor(),
          duration: Duration(seconds: 4),
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close clear data dialog
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('An error occurred while clearing data: $e'),
          backgroundColor: AppTheme.getErrorColor(),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  // Delete account method
  Future<void> _deleteAccount(String password) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.getErrorColor(),
              ),
              SizedBox(width: 3.w),
              Text('Deleting account...'),
            ],
          ),
        ),
      );

      // Verify password
      final passwordValid = await AuthService.verifyPassword(password);
      
      if (!passwordValid) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Invalid password. Please try again.'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }

      // Clear all financial data
      await AccountStorageService.clearAllAccounts();
      
      // Logout user
      await AuthService.logout();
      
      // Reset user data to completely logged out state
      setState(() {
        userData = {
          "id": null,
          "name": "Guest User",
          "email": "Not signed in",
          "avatar": "default",
          "accountStatus": "Standard Member",
          "lastBackup": "Never",
          "appVersion": "2.2.1"
        };
      });
      
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close delete account dialog

      // Navigate back to dashboard to trigger refresh
      Navigator.pushNamedAndRemoveUntil(
        context, 
        '/dashboard', 
        (route) => false
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account deleted successfully. You have been logged out.'),
          backgroundColor: AppTheme.getErrorColor(),
          duration: Duration(seconds: 4),
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close delete account dialog
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('An error occurred while deleting account: $e'),
          backgroundColor: AppTheme.getErrorColor(),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  // Show login/signup dialog
  void _showLoginDialog() async {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController emailController = TextEditingController();
    final TextEditingController passwordController = TextEditingController();
    final TextEditingController confirmPasswordController = TextEditingController();
    
    bool isSignUp = false;
    bool hasPasswordError = false;
    bool hasEmailError = false;
    bool hasNameError = false;
    bool hasConfirmPasswordError = false;
    
    // Pre-fill email with priority: current user email > saved email
    String? emailToFill;
    if (userData['email'] != null && userData['email'] != 'Not signed in') {
      emailToFill = userData['email'] as String;
    } else {
      emailToFill = await _getLastEmail();
    }
    
    if (emailToFill != null) {
      emailController.text = emailToFill;
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
        insetPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        title: Row(
          children: [
            Icon(
                isSignUp ? Icons.person_add : Icons.login,
              color: AppTheme.lightTheme.colorScheme.primary,
              size: 24,
            ),
            SizedBox(width: 2.w),
              Text(isSignUp ? 'Sign Up' : 'Log In'),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                  // Toggle between Sign In and Sign Up
                  Container(
                    margin: EdgeInsets.only(bottom: 2.h),
                    decoration: BoxDecoration(
                      color: AppTheme.lightTheme.colorScheme.surfaceVariant.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                isSignUp = false;
                              });
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 2.h, horizontal: 3.w),
                              decoration: BoxDecoration(
                                color: !isSignUp 
                                  ? AppTheme.lightTheme.colorScheme.primary 
                                  : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Sign In',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: !isSignUp 
                                    ? Colors.white 
                                    : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                isSignUp = true;
                              });
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 2.h, horizontal: 3.w),
                              decoration: BoxDecoration(
                                color: isSignUp 
                                  ? AppTheme.lightTheme.colorScheme.primary 
                                  : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Sign Up',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: isSignUp 
                                    ? Colors.white 
                                    : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Name field (only for Sign Up)
                  if (isSignUp) ...[
                    TextField(
                      controller: nameController,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        hintText: 'Enter your full name',
                        prefixIcon: Icon(
                          Icons.person_outline,
                          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: hasNameError
                                ? AppTheme.getErrorColor()
                                : AppTheme.lightTheme.colorScheme.outline,
                            width: hasNameError ? 2.0 : 1.0,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: hasNameError
                                ? AppTheme.getErrorColor()
                                : AppTheme.lightTheme.colorScheme.outline,
                            width: hasNameError ? 2.0 : 1.0,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: hasNameError
                                ? AppTheme.getErrorColor()
                                : AppTheme.lightTheme.colorScheme.primary,
                            width: 2.0,
                          ),
                        ),
                      ),
                      keyboardType: TextInputType.name,
                      onChanged: (value) {
                        if (hasNameError) {
                          setDialogState(() { hasNameError = false; });
                        }
                      },
                    ),
                    SizedBox(height: 2.h),
                  ],
                  
                  // Email field
                TextField(
                  controller: emailController,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    hintText: 'Enter your email',
                    prefixIcon: Icon(
                      Icons.email_outlined,
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: hasEmailError
                              ? AppTheme.getErrorColor()
                              : AppTheme.lightTheme.colorScheme.outline,
                          width: hasEmailError ? 2.0 : 1.0,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: hasEmailError
                              ? AppTheme.getErrorColor()
                              : AppTheme.lightTheme.colorScheme.outline,
                          width: hasEmailError ? 2.0 : 1.0,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: hasEmailError
                              ? AppTheme.getErrorColor()
                              : AppTheme.lightTheme.colorScheme.primary,
                          width: 2.0,
                        ),
                    ),
                  ),
                  keyboardType: TextInputType.emailAddress,
                    onChanged: (value) {
                      if (hasEmailError) {
                        setDialogState(() {
                          hasEmailError = false;
                        });
                      }
                    },
                ),
                SizedBox(height: 2.h),
                  
                  // Password field
                TextField(
                  controller: passwordController,
                  decoration: InputDecoration(
                    labelText: 'Password',
                      hintText: isSignUp ? 'Create a password' : 'Enter your password',
                    prefixIcon: Icon(
                      Icons.lock_outline,
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: hasPasswordError 
                              ? AppTheme.getErrorColor() 
                              : AppTheme.lightTheme.colorScheme.outline,
                          width: hasPasswordError ? 2.0 : 1.0,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: hasPasswordError 
                              ? AppTheme.getErrorColor() 
                              : AppTheme.lightTheme.colorScheme.outline,
                          width: hasPasswordError ? 2.0 : 1.0,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: hasPasswordError 
                              ? AppTheme.getErrorColor() 
                              : AppTheme.lightTheme.colorScheme.primary,
                          width: 2.0,
                        ),
                    ),
                  ),
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                    onChanged: (value) {
                      // Reset error state when user starts typing
                      if (hasPasswordError) {
                        setDialogState(() {
                          hasPasswordError = false;
                        });
                      }
                    },
                ),
                SizedBox(height: 2.h),
                  
                  // Forgot Password link (only for Sign In)
                  if (!isSignUp) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _showForgotPasswordDialog();
                        },
                        child: Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: AppTheme.lightTheme.colorScheme.primary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 1.h),
                  ],
                  
                  // Confirm Password field (only for Sign Up)
                  if (isSignUp) ...[
                    TextField(
                      controller: confirmPasswordController,
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        hintText: 'Confirm your password',
                        prefixIcon: Icon(
                          Icons.lock_reset,
                          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: hasConfirmPasswordError
                                ? AppTheme.getErrorColor()
                                : AppTheme.lightTheme.colorScheme.outline,
                            width: hasConfirmPasswordError ? 2.0 : 1.0,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: hasConfirmPasswordError
                                ? AppTheme.getErrorColor()
                                : AppTheme.lightTheme.colorScheme.outline,
                            width: hasConfirmPasswordError ? 2.0 : 1.0,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: hasConfirmPasswordError
                                ? AppTheme.getErrorColor()
                                : AppTheme.lightTheme.colorScheme.primary,
                            width: 2.0,
                          ),
                        ),
                      ),
                      obscureText: true,
                      keyboardType: TextInputType.visiblePassword,
                      onChanged: (value) {
                        if (hasConfirmPasswordError) {
                          setDialogState(() { hasConfirmPasswordError = false; });
                        }
                      },
                    ),
                    SizedBox(height: 2.h),
                  ],
                  
                  // Info container
                Container(
                  padding: EdgeInsets.all(3.w),
                  decoration: BoxDecoration(
                    color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppTheme.lightTheme.colorScheme.primary,
                        size: 20,
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                            isSignUp 
                              ? 'Create a new account with your name, email, and password.'
                              : 'Enter your credentials to sign in to your account.',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              // Validate inputs
                if (isSignUp) {
                  // Sign Up validation
                  final nameError = PasswordFunctions.validateName(nameController.text);
                  if (nameError != null) {
                    _showTopError(nameError);
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasNameError = v; }),
                );
                return;
              }
              
                  final emailError = PasswordFunctions.validateEmail(emailController.text);
                  if (emailError != null) {
                    _showTopError(emailError);
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasEmailError = v; }),
                );
                return;
              }
              
                  final passwordError = PasswordFunctions.validatePassword(passwordController.text);
                  if (passwordError != null) {
                    _showTopError(passwordError);
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasPasswordError = v; }),
                );
                return;
              }
              
                  if (!PasswordFunctions.isValidPassword(passwordController.text)) {
                    _showTopError(PasswordFunctions.getPasswordRequirementsText());
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasPasswordError = v; }),
                    );
                    return;
                  }
                  
                  final confirmError = PasswordFunctions.validatePasswordConfirmation(
                    passwordController.text, 
                    confirmPasswordController.text
                  );
                  if (confirmError != null) {
                    _showTopError(confirmError);
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasConfirmPasswordError = v; }),
                    );
                    return;
                  }
                  
                  // Handle sign up with async operations
                  _handleSignUp(
                    nameController.text.trim(),
                    emailController.text,
                    passwordController.text,
                  );
                } else {
                  // Sign In validation
                  final emailError = PasswordFunctions.validateEmail(emailController.text);
                  if (emailError != null) {
                    _showTopError(emailError);
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasEmailError = v; }),
                    );
                    return;
                  }
              
                  final passwordError = PasswordFunctions.validatePassword(passwordController.text);
                  if (passwordError != null) {
                    _showTopError(passwordError);
                    PasswordFunctions.flashErrorFlag(
                      setFlag: (v) => setDialogState(() { hasPasswordError = v; }),
                    );
                    return;
                  }
                  
                  // Handle sign in with async operations
                  _handleSignIn(
                    emailController.text,
                    passwordController.text,
                  );
                }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.lightTheme.colorScheme.primary,
              foregroundColor: Colors.white,
            ),
              child: Text(isSignUp ? 'Sign Up' : 'Log In'),
          ),
        ],
        ),
      ),
    );
  }

  // Handle sign up with async operations
  Future<void> _handleSignUp(String name, String email, String password) async {
    // Save email for persistence
    await _saveLastEmail(email);
    
    // Close dialog and perform sign up
    Navigator.pop(context);
    _registerUser(name, email, password);
  }

  // Handle sign in with async operations
  Future<void> _handleSignIn(String email, String password) async {
    // Save email for persistence
    await _saveLastEmail(email);
    
    // Close dialog and perform login
    Navigator.pop(context);
    _loginUser(email, password);
  }

  // Show logout dialog
  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.logout,
              color: AppTheme.getWarningColor(),
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text(
              'Log Out',
              style: TextStyle(color: AppTheme.getWarningColor()),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(3.w),
              decoration: BoxDecoration(
                color: AppTheme.getWarningColor().withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTheme.getWarningColor().withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: AppTheme.getWarningColor(),
                    size: 20,
                  ),
                  SizedBox(width: 2.w),
                  Expanded(
                    child: Text(
                      'Are you sure you want to log out? You will need to sign in again to access your account.',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.getWarningColor(),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _logoutUser();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.getWarningColor(),
              foregroundColor: Colors.white,
            ),
            child: Text('Log Out'),
          ),
        ],
      ),
    );
  }

  // Login user method
  Future<void> _loginUser(String email, String password) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.lightTheme.colorScheme.primary,
              ),
              SizedBox(width: 3.w),
              Text('Signing in...'),
            ],
          ),
        ),
      );

      // If user was using the app as Guest, clear any guest data before logging in
      try {
        await AccountStorageService.clearAllAccounts();
      } catch (_) {}
      try {
        await TransactionService.clearAllTransactions();
      } catch (_) {}
      try {
        await AccountStorageService.clearFormData();
      } catch (_) {}

      // Call AuthService to login
      final result = await AuthService.login(email, password);
      
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close login dialog

      if (result['success'] as bool) {
        // Update user data from result
        final userDataFromResult = result['userData'] as Map<String, dynamic>?;
        if (userDataFromResult != null) {
          setState(() {
            userData = userDataFromResult;
          });
        } else {
          // Fallback to get current user
        final currentUser = await AuthService.getCurrentUser();
        if (currentUser != null) {
          setState(() {
            userData = currentUser;
          });
          }
        }
        
        // Sync any local accounts to this user, then prefetch/cache from backend
        try {
          await AccountStorageService.syncToFirebase();
          await AccountStorageService.getAccounts();
        } catch (_) {}
        // Sync any local accounts/transactions to this user, then prefetch/cache from backend
        try {
          await AccountStorageService.syncToFirebase();
          await AccountStorageService.getAccounts();
          await TransactionService.syncToFirebase();
          await TransactionService.getTransactions();
        } catch (_) {}

        _showTopSuccess(result['message'] as String? ?? 'Successfully signed in');

        // Navigate to dashboard to auto-refresh UI with the user's data
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.dashboard,
            (route) => false,
          );
        }
      } else {
        final errorMessage = result['message'] as String? ?? 'Login failed. Please check your credentials and try again.';
        _showTopError(errorMessage);
      }
          } catch (e) {
        Navigator.pop(context); // Close loading dialog
        Navigator.pop(context); // Close login dialog
        
        _showTopError('An error occurred during login: $e');
      }
  }

  // Register user method
  Future<void> _registerUser(String name, String email, String password) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.lightTheme.colorScheme.primary,
              ),
              SizedBox(width: 3.w),
              Text('Creating account...'),
            ],
          ),
        ),
      );

            // Call AuthService to register
      final result = await AuthService.register(name, email, password);
      
      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Close signup dialog

      if (result['success'] as bool) {
        // Update user data from result
        final userDataFromResult = result['userData'] as Map<String, dynamic>?;
        if (userDataFromResult != null) {
          setState(() {
            userData = userDataFromResult;
          });
      } else {
          // Fallback to get current user
          final currentUser = await AuthService.getCurrentUser();
          if (currentUser != null) {
            setState(() {
              userData = currentUser;
            });
          }
        }
        
        // Sync any local accounts to this user, then prefetch/cache from backend
        try {
          await AccountStorageService.syncToFirebase();
          await AccountStorageService.getAccounts();
        } catch (_) {}
        // Sync any local accounts/transactions to this user, then prefetch/cache from backend
        try {
          await AccountStorageService.syncToFirebase();
          await AccountStorageService.getAccounts();
          await TransactionService.syncToFirebase();
          await TransactionService.getTransactions();
        } catch (_) {}

        _showTopSuccess(result['message'] as String? ?? 'Account created successfully! Welcome, $name!');

        // Navigate to dashboard to auto-refresh UI with the user's data
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.dashboard,
            (route) => false,
          );
        }
      } else {
        final errorMessage = result['message'] as String? ?? 'Registration failed. The email might already be in use. Please try again.';
        _showTopError(errorMessage);
      }
          } catch (e) {
        Navigator.pop(context); // Close loading dialog
        Navigator.pop(context); // Close signup dialog
        
        _showTopError('An error occurred during registration: $e');
      }
  }

  // Enhanced forgot password dialog
  void _showForgotPasswordDialog() async {
    final TextEditingController emailController = TextEditingController();
    bool isEmailValid = false;
    
    // Pre-fill email with priority: current user email > saved email
    String? emailToFill;
    if (userData['email'] != null && userData['email'] != 'Not signed in') {
      emailToFill = userData['email'] as String;
    } else {
      emailToFill = await _getLastEmail();
    }
    
    if (emailToFill != null) {
      emailController.text = emailToFill;
      // Trigger email validation for pre-filled email - temporarily disabled for sandbox testing
      // final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
      // isEmailValid = emailRegex.hasMatch(emailToFill);
      isEmailValid = true; // Allow any email format for testing
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          insetPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
          title: Row(
            children: [
              Icon(
                Icons.lock_reset,
                color: AppTheme.lightTheme.colorScheme.primary,
                size: 24,
              ),
              SizedBox(width: 2.w),
              Text('Reset Password'),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(3.w),
                    decoration: BoxDecoration(
                      color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: AppTheme.lightTheme.colorScheme.primary,
                          size: 20,
                        ),
                        SizedBox(width: 2.w),
                        Expanded(
                          child: Text(
                            'Enter your email address and we\'ll send you a link to reset your password.',
                            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 3.h),
                  TextField(
                    controller: emailController,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      hintText: 'Enter your email address',
                      prefixIcon: Icon(
                        Icons.email_outlined,
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      suffixIcon: emailController.text.isNotEmpty
                          ? Icon(
                              isEmailValid ? Icons.check_circle : Icons.error,
                              color: isEmailValid 
                                  ? AppTheme.getSuccessColor() 
                                  : AppTheme.getErrorColor(),
                              size: 20,
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      errorText: emailController.text.isNotEmpty && !isEmailValid
                          ? 'Please enter a valid email address'
                          : null,
                    ),
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (value) {
                      final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
                      setDialogState(() {
                        isEmailValid = emailRegex.hasMatch(value.trim());
                      });
                    },
                  ),
                  SizedBox(height: 2.h),
                  // Debug option (developer only) - commented out to hide from users
                  // if (kDebugMode) ...[
                  //   Divider(),
                  //   ListTile(
                  //     leading: Icon(
                  //       Icons.bug_report,
                  //       color: AppTheme.lightTheme.colorScheme.secondary,
                  //       size: 20,
                  //     ),
                  //     title: Text(
                  //       'Debug Firebase Config',
                  //       style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                  //         color: AppTheme.lightTheme.colorScheme.secondary,
                  //       ),
                  //     ),
                  //     onTap: () {
                  //       Navigator.pop(context);
                  //       _debugFirebaseConfig();
                  //     },
                  //   ),
                  // ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: emailController.text.isNotEmpty && isEmailValid
                  ? () {
                      _resetPassword(emailController.text.trim());
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.lightTheme.colorScheme.primary,
                foregroundColor: Colors.white,
              ),
              child: Text('Send Reset Link'),
            ),
          ],
        ),
      ),
    );
  }

  // Enhanced reset password method
  Future<void> _resetPassword(String email) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.lightTheme.colorScheme.primary,
              ),
              SizedBox(width: 3.w),
              Text('Sending reset link...'),
            ],
          ),
        ),
      );

      // Call enhanced AuthService to reset password
      final result = await AuthService.resetPassword(email);
      
      Navigator.pop(context); // Close loading dialog

      if (result['success'] as bool) {
        // Success case - save email and close dialog
        await _saveLastEmail(email);
        Navigator.pop(context); // Close forgot password dialog
        _showTopSuccess(result['message'] as String);
      } else {
        // Error case with detailed message - keep dialog open
        final errorMessage = result['message'] as String;
        final errorCode = result['errorCode'] as String;
        
        // Show detailed error dialog for certain error types
        if (errorCode == 'user-not-found' || errorCode == 'too-many-requests') {
          _showDetailedErrorDialog(errorMessage, errorCode);
        } else {
          _showTopError(errorMessage);
        }
      }
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      // Don't close forgot password dialog on unexpected errors
      
      _showTopError('An unexpected error occurred: $e');
    }
  }

  // Show detailed error dialog for specific error types
  void _showDetailedErrorDialog(String message, String errorCode) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.error_outline,
              color: AppTheme.getErrorColor(),
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text('Password Reset Error'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: AppTheme.lightTheme.textTheme.bodyMedium,
            ),
            SizedBox(height: 2.h),
            if (errorCode == 'user-not-found') ...[
              Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '💡 Suggestions:',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.lightTheme.colorScheme.primary,
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      '• Check if the email address is correct\n• Try creating a new account if you don\'t have one\n• Contact support if you need assistance',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (errorCode == 'too-many-requests') ...[
              Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: AppTheme.getWarningColor().withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.getWarningColor().withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '⏰ Rate Limited:',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.getWarningColor(),
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      '• Please wait 5-10 minutes before trying again\n• This is a security measure to prevent abuse\n• You can try again later',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
          if (errorCode == 'user-not-found')
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _showLoginDialog(); // Open sign-up dialog
              },
              child: Text('Create Account'),
            ),
        ],
      ),
    );
  }

  // Show data clearing information dialog
  void _showDataClearingInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.cleaning_services_rounded,
              color: AppTheme.lightTheme.colorScheme.primary,
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text('About Data Clearing'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'The Clear All Data feature provides a comprehensive way to reset your app while maintaining your user account.',
                style: AppTheme.lightTheme.textTheme.bodyMedium,
              ),
              SizedBox(height: 3.h),
              
              _buildInfoSection(
                'What Gets Cleared',
                [
                  '• All financial accounts (credit cards, loans, bank accounts)',
                  '• Complete transaction history and balances',
                  '• App preferences and settings',
                  '• Referral progress and rewards data',
                  '• Cached data and temporary files',
                ],
                Icons.delete_forever,
                AppTheme.getErrorColor(),
              ),
              
              SizedBox(height: 2.h),
              
              _buildInfoSection(
                'What Stays Safe',
                [
                  '• Your user account and login credentials',
                  '• App version and basic app data',
                  '• Firebase authentication tokens',
                ],
                Icons.security,
                AppTheme.getSuccessColor(),
              ),
              
              SizedBox(height: 2.h),
              
              _buildInfoSection(
                'When to Use This',
                [
                  '• Starting fresh with a clean slate',
                  '• Resolving app issues or corruption',
                  '• Removing old financial data',
                  '• Testing or development purposes',
                ],
                Icons.help_outline,
                AppTheme.lightTheme.colorScheme.primary,
              ),
              
              SizedBox(height: 2.h),
              
              Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: AppTheme.getWarningColor().withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.getWarningColor().withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.getWarningColor(),
                      size: 20,
                    ),
                    SizedBox(width: 3.w),
                    Expanded(
                      child: Text(
                        '⚠️ This action cannot be undone. All cleared data will be permanently deleted.',
                        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.getWarningColor(),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Got It'),
          ),
        ],
      ),
    );
  }

  // Build info section for the dialog
  Widget _buildInfoSection(String title, List<String> items, IconData icon, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 20),
            SizedBox(width: 2.w),
            Text(
              title,
              style: AppTheme.lightTheme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.lightTheme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
        SizedBox(height: 1.h),
        ...items.map((item) => Padding(
          padding: EdgeInsets.only(left: 4.w, bottom: 0.5.h),
          child: Text(
            item,
            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
          ),
        )),
      ],
    );
  }

  // Show error message in front of all UI (keeps dialog and keyboard open)
  void _showTopError(String message) {
    _showForegroundBanner(
      message: message,
      backgroundColor: AppTheme.getErrorColor(),
      icon: Icons.error_outline,
    );
  }

  // Save last entered email for persistence
  Future<void> _saveLastEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_entered_email', email);
    } catch (e) {
      print('Error saving last email: $e');
    }
  }

  // Get last entered email for persistence
  Future<String?> _getLastEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('last_entered_email');
    } catch (e) {
      print('Error getting last email: $e');
      return null;
    }
  }

  // Clear last entered email (for logout)
  Future<void> _clearLastEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_entered_email');
    } catch (e) {
      print('Error clearing last email: $e');
    }
  }

  // Show success message in front of all UI (keeps dialog and keyboard open)
  void _showTopSuccess(String message) {
    _showForegroundBanner(
      message: message,
      backgroundColor: AppTheme.getSuccessColor(),
      icon: Icons.check_circle_outline,
    );
  }

  // Helper: display a temporary overlay banner above everything
  void _showForegroundBanner({
    required String message,
    required Color backgroundColor,
    required IconData icon,
    Duration duration = const Duration(seconds: 4),
  }) {
    // Remove any existing banner and timer
    _bannerTimer?.cancel();
    _bannerTimer = null;
    _bannerEntry?.remove();
    _bannerEntry = null;

    final overlay = Overlay.of(context, rootOverlay: true)!;

    _bannerEntry = OverlayEntry(
      builder: (context) {
        return IgnorePointer(
          ignoring: true,
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  margin: EdgeInsets.only(top: 2.w, left: 2.w, right: 2.w),
                  padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.5.h),
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: Colors.white, size: 20),
                      SizedBox(width: 2.w),
                      Flexible(
                        child: Text(
                          message,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.left,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_bannerEntry!);
    _bannerTimer = Timer(duration, () {
      _bannerEntry?.remove();
      _bannerEntry = null;
    });
  }

  // Debug Firebase configuration
  Future<void> _debugFirebaseConfig() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.lightTheme.colorScheme.primary,
              ),
              SizedBox(width: 3.w),
              Text('Checking Firebase config...'),
            ],
          ),
        ),
      );

      final result = await AuthService.debugFirebaseConfig();
      
      Navigator.pop(context); // Close loading dialog

      // Show debug results
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(
                result['success'] as bool ? Icons.check_circle : Icons.error,
                color: result['success'] as bool 
                    ? AppTheme.getSuccessColor() 
                    : AppTheme.getErrorColor(),
                size: 24,
              ),
              SizedBox(width: 2.w),
              Text('Firebase Debug Info'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDebugItem('Status', result['success'] as bool ? '✅ Connected' : '❌ Error'),
                _buildDebugItem('Firebase Initialized', result['firebaseInitialized'] as bool ? 'Yes' : 'No'),
                _buildDebugItem('Current User', result['currentUser'] as String),
                if (result['success'] as bool) ...[
                  _buildDebugItem('Project ID', result['config']['projectId'] as String),
                  _buildDebugItem('App Name', result['config']['appName'] as String),
                  _buildDebugItem('Auth Enabled', result['config']['authEnabled'] as bool ? 'Yes' : 'No'),
                  _buildDebugItem('Timestamp', result['timestamp'] as String),
                ] else ...[
                  _buildDebugItem('Error', result['message'] as String),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close'),
            ),
            if (!(result['success'] as bool))
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _showFirebaseSetupGuide();
                },
                child: Text('Setup Guide'),
              ),
          ],
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Debug error: $e'),
          backgroundColor: AppTheme.getErrorColor(),
        ),
      );
    }
  }

  Widget _buildDebugItem(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 0.5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30.w,
            child: Text(
              '$label:',
              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.lightTheme.colorScheme.primary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showFirebaseSetupGuide() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.help_outline,
              color: AppTheme.lightTheme.colorScheme.primary,
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text('Firebase Setup Guide'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'To fix Firebase configuration issues:',
                style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 2.h),
              _buildSetupStep('1', 'Check Firebase Console', 'Ensure your project is properly configured'),
              _buildSetupStep('2', 'Verify google-services.json', 'Make sure the file is in android/app/'),
              _buildSetupStep('3', 'Check GoogleService-Info.plist', 'Ensure it\'s in ios/Runner/'),
              _buildSetupStep('4', 'Enable Authentication', 'Enable Email/Password in Firebase Console'),
              _buildSetupStep('5', 'Configure Password Reset', 'Set action URL to prosperpro://reset-password'),
              SizedBox(height: 2.h),
              Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  '💡 Need help? Contact support with the debug information above.',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildSetupStep(String number, String title, String description) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 1.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6.w,
            height: 6.w,
            decoration: BoxDecoration(
              color: AppTheme.lightTheme.colorScheme.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                number,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SizedBox(width: 3.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  description,
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Logout user method
  Future<void> _logoutUser() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                color: AppTheme.getWarningColor(),
              ),
              SizedBox(width: 3.w),
              Text('Signing out...'),
            ],
          ),
        ),
      );

      // Call AuthService to logout
      final success = await AuthService.logout();
      
      Navigator.pop(context); // Close loading dialog

      if (success) {
        try {
          await EntitlementsService.instance.resetOnLogout();
        } catch (_) {}
        // Clear saved email to reset login form
        await _clearLastEmail();
        // Clear any locally cached accounts so they don't leak across users
        try {
          await AccountStorageService.clearAllAccounts();
        } catch (_) {}
        
        // Reset user data to logged out state
        setState(() {
          userData = {
            "id": null,
            "name": "Guest User",
            "email": "Not signed in",
            "avatar": "default",
            "accountStatus": "Standard Member",
            "lastBackup": "Never",
            "appVersion": "2.2.1"
          };
        });
        
        _showTopSuccess('Successfully signed out');
      } else {
        _showTopError('Logout failed. Please try again.');
      }
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      
        _showTopError('An error occurred during logout: $e');
    }
  }
}
