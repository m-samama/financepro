import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';

class TransactionOptionsWidget extends StatelessWidget {
  final bool isRecurring;
  final bool isSplitTransaction;
  final bool isBusinessExpense;
  final Function(bool) onRecurringChanged;
  final Function(bool) onSplitChanged;
  final Function(bool) onBusinessChanged;

  const TransactionOptionsWidget({
    Key? key,
    required this.isRecurring,
    required this.isSplitTransaction,
    required this.isBusinessExpense,
    required this.onRecurringChanged,
    required this.onSplitChanged,
    required this.onBusinessChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Transaction Options',
          style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppTheme.lightTheme.colorScheme.onSurface,
          ),
        ),
        SizedBox(height: 1.h),
        Container(
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: AppTheme.lightTheme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.lightTheme.colorScheme.outline,
              width: 1,
            ),
          ),
          child: Column(
            children: [
              // Recurring Transaction
              Row(
                children: [
                  CustomIconWidget(
                    iconName: 'repeat',
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  SizedBox(width: 3.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recurring Transaction',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.lightTheme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          'Set up automatic recurring payments',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppTheme
                                .lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isRecurring,
                    onChanged: onRecurringChanged,
                    activeColor: AppTheme.getSuccessColor(),
                  ),
                ],
              ),

              SizedBox(height: 2.h),

              // Split Transaction
              Row(
                children: [
                  CustomIconWidget(
                    iconName: 'call_split',
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  SizedBox(width: 3.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Split Transaction',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.lightTheme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          'Divide this expense across multiple categories',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppTheme
                                .lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isSplitTransaction,
                    onChanged: onSplitChanged,
                    activeColor: AppTheme.getSuccessColor(),
                  ),
                ],
              ),

              SizedBox(height: 2.h),

              // Business Expense
              Row(
                children: [
                  CustomIconWidget(
                    iconName: 'business',
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  SizedBox(width: 3.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Business Expense',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.lightTheme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          'Mark as tax-deductible business expense',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppTheme
                                .lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isBusinessExpense,
                    onChanged: onBusinessChanged,
                    activeColor: AppTheme.getSuccessColor(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
