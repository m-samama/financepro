import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import '../../../core/app_export.dart';

/// Informative summary widget for data clearing functionality
/// Displays in settings to explain what data clearing does
class DataClearingSummaryWidget extends StatelessWidget {
  final VoidCallback onLearnMore;
  final VoidCallback onClearData;

  const DataClearingSummaryWidget({
    Key? key,
    required this.onLearnMore,
    required this.onClearData,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          SizedBox(height: 3.h),
          _buildDescription(),
          SizedBox(height: 3.h),
          _buildDataTypes(),
          SizedBox(height: 3.h),
          _buildActions(),
        ],
      ),
    );
  }

  /// Build the header section
  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(2.5.w),
          decoration: BoxDecoration(
            color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.cleaning_services_rounded,
            color: AppTheme.lightTheme.colorScheme.primary,
            size: 24,
          ),
        ),
        SizedBox(width: 3.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Data Management',
                style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.lightTheme.colorScheme.onSurface,
                ),
              ),
              SizedBox(height: 0.5.h),
              Text(
                'Keep your app organized and secure',
                style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Build the description section
  Widget _buildDescription() {
    // Commented out - redundant information already available in "Learn More" button
    return const SizedBox.shrink();
    
    // Original implementation (commented out):
    // return Container(
    //   padding: EdgeInsets.all(3.w),
    //   decoration: BoxDecoration(
    //     color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.05),
    //     borderRadius: BorderRadius.circular(12),
    //     border: Border.all(
    //       color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
    //       ),
    //   ),
    //   child: Row(
    //     children: [
    //       Icon(
    //       Icons.info_outline,
    //       color: AppTheme.lightTheme.colorScheme.primary,
    //       size: 20,
    //       ),
    //       SizedBox(width: 3.w),
    //       Expanded(
    //         child: Text(
    //           'The Clear All Data feature allows you to completely reset your app while keeping your user account. This is useful if you want to start fresh or if you\'re experiencing issues.',
    //           style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
    //             color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
    //             height: 1.4,
    //           ),
    //         ),
    //       ),
    //     ],
    //   ),
    // );
  }

  /// Build the data types section
  Widget _buildDataTypes() {
    // Commented out - redundant information already shown in confirmation dialog
    return const SizedBox.shrink();
    
    // Original implementation (commented out):
    // return Column(
    //   crossAxisAlignment: CrossAxisAlignment.start,
    //   children: [
    //     Text(
    //       'What Gets Cleared:',
    //       style: AppTheme.lightTheme.textTheme.titleSmall?.copyWith(
    //         fontWeight: FontWeight.w600,
    //         color: AppTheme.lightTheme.colorScheme.onSurface,
    //       ),
    //     ),
    //     SizedBox(height: 2.h),
    //     
    //     // Financial data
    //     _buildDataTypeItem(
    //       icon: Icons.account_balance,
    //       title: 'Financial Accounts',
    //       description: 'Credit cards, loans, bank accounts',
    //       color: AppTheme.getErrorColor(),
    //     ),
    //     
    //     _buildDataTypeItem(
    //       icon: Icons.receipt_long,
    //       title: 'Transaction History',
    //       description: 'All past transactions and balances',
    //       color: AppTheme.getErrorColor(),
    //     ),
    //     
    //     _buildDataTypeItem(
    //       icon: Icons.settings,
    //       title: 'App Preferences',
    //       description: 'Theme, notifications, settings',
    //       color: AppTheme.lightTheme.colorScheme.secondary,
    //     ),
    //     
    //     _buildDataTypeItem(
    //       icon: Icons.people,
    //       title: 'Referral Progress',
    //       description: 'Referral status and rewards',
    //       color: AppTheme.lightTheme.colorScheme.secondary,
    //     ),
    //     
    //     _buildDataTypeItem(
    //       icon: Icons.cached,
    //       title: 'Cached Data',
    //       description: 'Temporary files and app cache',
    //       color: AppTheme.lightTheme.colorScheme.secondary,
    //     ),
    //   ],
    //   );
  }

  /// Build individual data type item
  Widget _buildDataTypeItem({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 1.5.h),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(2.w),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              color: color,
              size: 16,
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

  /// Build the action buttons
  Widget _buildActions() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onLearnMore,
            icon: Icon(
              Icons.help_outline,
              size: 18,
              color: AppTheme.lightTheme.colorScheme.primary,
            ),
            label: Text(
              'Learn More',
              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.lightTheme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 2.5.h),
              side: BorderSide(
                color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.3),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        SizedBox(width: 3.w),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: onClearData,
            icon: Icon(
              Icons.delete_forever,
              size: 18,
              color: Colors.white,
            ),
            label: Text(
              'Clear All Data',
              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.getErrorColor(),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 2.5.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 2,
            ),
          ),
        ),
      ],
    );
  }
}
