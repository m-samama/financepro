import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import '../../../core/app_export.dart';
import '../../../core/services/data_management_service.dart';

/// Enhanced confirmation dialog for data operations
/// Provides crystal-clear information about what will happen
/// Handles both data clearing and account deletion
class DataOperationConfirmationDialog extends StatefulWidget {
  final DataOperationType operationType;
  
  const DataOperationConfirmationDialog({
    Key? key,
    this.operationType = DataOperationType.clear, // Default to clear for backward compatibility
  }) : super(key: key);

  @override
  State<DataOperationConfirmationDialog> createState() => _DataOperationConfirmationDialogState();
}

class _DataOperationConfirmationDialogState extends State<DataOperationConfirmationDialog> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmTextController = TextEditingController();
  
  bool _passwordVisible = false;
  bool _isPasswordValid = false;
  bool _isConfirmTextValid = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmTextController.dispose();
    super.dispose();
  }

  /// Check if user can proceed with data clearing
  bool get _canProceed => _isPasswordValid && _isConfirmTextValid;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 90.w,
        constraints: BoxConstraints(
          maxHeight: 85.h,
        ),
        decoration: BoxDecoration(
          color: AppTheme.lightTheme.colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildWarningSection(),
                    _buildDataImpactSection(),
                    _buildSecuritySection(),
                    _buildConfirmationSection(),
                  ],
                ),
              ),
            ),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  /// Build the header with icon and title
  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.all(5.w),
      decoration: BoxDecoration(
        color: AppTheme.getErrorColor().withValues(alpha: 0.1),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(3.w),
            decoration: BoxDecoration(
              color: AppTheme.getErrorColor().withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.getErrorColor(),
              size: 28,
            ),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.operationType == DataOperationType.delete 
                      ? 'Delete Account' 
                      : 'Clear All Data',
                  style: AppTheme.lightTheme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getErrorColor(),
                  ),
                ),
                SizedBox(height: 0.5.h),
                Text(
                  widget.operationType == DataOperationType.delete
                      ? 'This will permanently remove your account'
                      : 'This action cannot be undone',
                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                    color: AppTheme.getErrorColor().withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Build the warning section
  Widget _buildWarningSection() {
    return Container(
      margin: EdgeInsets.all(5.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.getErrorColor().withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.getErrorColor().withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: AppTheme.getErrorColor(),
            size: 24,
          ),
          SizedBox(width: 3.w),
          Expanded(
            child: Text(
              widget.operationType == DataOperationType.delete
                  ? 'This will permanently delete ALL your financial data AND completely remove your user account. You will need to create a new account to use the app again. This action cannot be undone.'
                  : 'This will permanently delete ALL your financial data and reset your app to default settings. Your user account will remain but will be reset to Standard Member status.',
              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.getErrorColor(),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build the data impact section with clear breakdown
  Widget _buildDataImpactSection() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 5.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What Will Be Cleared:',
            style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppTheme.lightTheme.colorScheme.onSurface,
            ),
          ),
          SizedBox(height: 2.h),
          
          // Financial Data
          _buildImpactItem(
            icon: Icons.account_balance,
            title: 'Financial Accounts',
            description: 'All credit cards, loans, and bank accounts',
            color: AppTheme.getErrorColor(),
          ),
          
          _buildImpactItem(
            icon: Icons.receipt_long,
            title: 'Transactions',
            description: 'All transaction history and balances',
            color: AppTheme.getErrorColor(),
          ),
          
          _buildImpactItem(
            icon: Icons.settings,
            title: 'App Preferences',
            description: 'Theme, notifications, and app settings',
            color: AppTheme.lightTheme.colorScheme.secondary,
          ),
          
          _buildImpactItem(
            icon: Icons.people,
            title: 'Referral Progress',
            description: 'Referral status and rewards data',
            color: AppTheme.lightTheme.colorScheme.secondary,
          ),
          
          _buildImpactItem(
            icon: Icons.cached,
            title: 'Cached Data',
            description: 'Temporary files and app cache',
            color: AppTheme.lightTheme.colorScheme.secondary,
          ),
        ],
      ),
    );
  }

  /// Build individual impact item
  Widget _buildImpactItem({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 2.h),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(2.w),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: color,
              size: 20,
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
                    color: AppTheme.lightTheme.colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: 0.5.h),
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

  /// Build the security section
  Widget _buildSecuritySection() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 5.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Security Verification:',
            style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppTheme.lightTheme.colorScheme.onSurface,
            ),
          ),
          SizedBox(height: 2.h),
          
          // Password field
          TextField(
            controller: _passwordController,
            obscureText: !_passwordVisible,
            onChanged: (value) {
              setState(() {
                _isPasswordValid = value.isNotEmpty;
              });
            },
            decoration: InputDecoration(
              labelText: 'Enter your password',
              hintText: 'Password',
              prefixIcon: Icon(
                Icons.lock_outline,
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                size: 20,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _passwordVisible ? Icons.visibility_off : Icons.visibility,
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                ),
                onPressed: () {
                  setState(() {
                    _passwordVisible = !_passwordVisible;
                  });
                },
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: _isPasswordValid 
                      ? AppTheme.getSuccessColor()
                      : AppTheme.lightTheme.colorScheme.outline,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: _isPasswordValid 
                      ? AppTheme.getSuccessColor()
                      : AppTheme.lightTheme.colorScheme.outline,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: AppTheme.lightTheme.colorScheme.primary,
                  width: 2,
                ),
              ),
            ),
          ),
          
          SizedBox(height: 2.h),
          
          // Confirmation text field
          TextField(
            controller: _confirmTextController,
            onChanged: (value) {
              setState(() {
                final requiredText = widget.operationType == DataOperationType.delete ? 'DELETE' : 'CLEAR';
                _isConfirmTextValid = value == requiredText;
              });
            },
            decoration: InputDecoration(
              labelText: widget.operationType == DataOperationType.delete 
                  ? 'Type "DELETE" to confirm' 
                  : 'Type "CLEAR" to confirm',
              hintText: widget.operationType == DataOperationType.delete ? 'DELETE' : 'CLEAR',
              prefixIcon: Icon(
                Icons.delete_forever,
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                size: 20,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: _isConfirmTextValid 
                      ? AppTheme.getSuccessColor()
                      : AppTheme.lightTheme.colorScheme.outline,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: _isConfirmTextValid 
                      ? AppTheme.getSuccessColor()
                      : AppTheme.lightTheme.colorScheme.outline,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: AppTheme.lightTheme.colorScheme.primary,
                  width: 2,
                ),
              ),
            ),
          ),
          
          SizedBox(height: 2.h),
          
          // Security info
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
                  Icons.security,
                  color: AppTheme.lightTheme.colorScheme.primary,
                  size: 20,
                ),
                SizedBox(width: 3.w),
                Expanded(
                  child: Text(
                    'This two-step verification ensures only you can clear your data. Your password is verified and you must type "CLEAR" to proceed.',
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
    );
  }

  /// Build the confirmation section
  Widget _buildConfirmationSection() {
    return Container(
      margin: EdgeInsets.all(5.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: AppTheme.lightTheme.colorScheme.primary,
                size: 20,
              ),
              SizedBox(width: 3.w),
              Text(
                'What Happens Next:',
                style: AppTheme.lightTheme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.lightTheme.colorScheme.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 2.h),
                  Text(
          widget.operationType == DataOperationType.delete
              ? '• You\'ll see a progress dialog showing the deletion process\n'
                '• All data will be removed from your device and Firebase\n'
                '• Your user account will be completely deleted\n'
                '• You\'ll be logged out and taken to the login screen\n'
                '• You\'ll need to create a new account to use the app again'
              : '• You\'ll see a progress dialog showing the clearing process\n'
                '• All data will be removed from your device and Firebase\n'
                '• Your app will reset to default settings\n'
                '• You\'ll remain logged in but as a Standard Member\n'
                '• You can start fresh with a clean slate',
            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  /// Build the action buttons
  Widget _buildActions() {
    return Container(
      padding: EdgeInsets.all(5.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surface,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 3.h),
                side: BorderSide(
                  color: AppTheme.lightTheme.colorScheme.outline,
                ),
              ),
              child: Text(
                'Cancel',
                style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                  color: AppTheme.lightTheme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          SizedBox(width: 3.w),
          Expanded(
            child: ElevatedButton(
              onPressed: _canProceed ? () {
                Navigator.of(context).pop({
                  'password': _passwordController.text,
                  'confirmed': true,
                });
              } : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.getErrorColor(),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 3.h),
                disabledBackgroundColor: AppTheme.lightTheme.colorScheme.surfaceVariant,
              ),
              child: Text(
                widget.operationType == DataOperationType.delete 
                    ? 'Delete Account' 
                    : 'Clear All Data',
                style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                  color: _canProceed ? Colors.white : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
