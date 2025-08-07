import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';

class RecentTransactionsWidget extends StatelessWidget {
  final List<Map<String, dynamic>> transactions;
  final Function(Map<String, dynamic>) onTransactionTap;
  final Function(Map<String, dynamic>) onTransactionLongPress;

  const RecentTransactionsWidget({
    super.key,
    required this.transactions,
    required this.onTransactionTap,
    required this.onTransactionLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color:
                AppTheme.lightTheme.colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      // Use ClipRRect to ensure the overlay's corners are also rounded
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            // Your existing transaction list
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: transactions.length > 5 ? 5 : transactions.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
                indent: 20.w,
              ),
              itemBuilder: (context, index) {
                final transaction = transactions[index];
                return _buildTransactionItem(transaction);
              },
            ),

            // NEW: "Coming Soon" Overlay
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  // Semi-transparent background, consistent with the chart
                  color: AppTheme.lightTheme.colorScheme.scrim.withOpacity(0.3),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.rocket_launch_outlined,
                        color: AppTheme.lightTheme.colorScheme.onPrimary,
                        size: 48,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Premium Features\nComing Soon',
                        style: AppTheme.lightTheme.textTheme.headlineSmall?.copyWith(
                          color: AppTheme.lightTheme.colorScheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionItem(Map<String, dynamic> transaction) {
    final isDebit = transaction["isDebit"] as bool;
    final amount = transaction["amount"] as double;

    return GestureDetector(
      onTap: () => onTransactionTap(transaction),
      onLongPress: () => onTransactionLongPress(transaction),
      child: Container(
        padding: EdgeInsets.all(4.w),
        child: Row(
          children: [
            // Category Icon
            Container(
              width: 12.w,
              height: 6.h,
              decoration: BoxDecoration(
                color: _getCategoryColor(transaction["category"])
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: CustomIconWidget(
                iconName: transaction["categoryIcon"],
                color: _getCategoryColor(transaction["category"]),
                size: 24,
              ),
            ),
            SizedBox(width: 4.w),

            // Transaction Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction["merchant"],
                    style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 0.5.h),
                  Row(
                    children: [
                      Text(
                        transaction["category"],
                        style:
                            AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color:
                              AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 2.w, vertical: 0.2.h),
                        decoration: BoxDecoration(
                          color: AppTheme.lightTheme.colorScheme.primary
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          transaction["account"],
                          style: AppTheme.lightTheme.textTheme.labelSmall
                              ?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 0.5.h),
                  Text(
                    transaction["date"],
                    style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            // Amount
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${isDebit ? '-' : '+'}\$${amount.abs().toStringAsFixed(2)}',
                  style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                    color: isDebit
                        ? AppTheme.getErrorColor()
                        : AppTheme.getSuccessColor(),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 0.5.h),
                CustomIconWidget(
                  iconName: isDebit ? 'arrow_downward' : 'arrow_upward',
                  color: isDebit
                      ? AppTheme.getErrorColor()
                      : AppTheme.getSuccessColor(),
                  size: 16,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food & dining':
        return const Color(0xFFFF6B35);
      case 'gas & fuel':
        return const Color(0xFF2E5984);
      case 'income':
        return AppTheme.getSuccessColor();
      case 'shopping':
        return const Color(0xFF9C27B0);
      case 'entertainment':
        return const Color(0xFFE91E63);
      default:
        return AppTheme.lightTheme.colorScheme.primary;
    }
  }
}