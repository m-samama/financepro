import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';

class SpendingChartWidget extends StatefulWidget {
  const SpendingChartWidget({super.key});

  @override
  State<SpendingChartWidget> createState() => _SpendingChartWidgetState();
}

class _SpendingChartWidgetState extends State<SpendingChartWidget> {
  bool _isExpanded = false;

  // Mock spending data for the last 7 days
  final List<Map<String, dynamic>> spendingData = [
    {"day": "Mon", "amount": 125.50},
    {"day": "Tue", "amount": 89.25},
    {"day": "Wed", "amount": 234.75},
    {"day": "Thu", "amount": 156.00},
    {"day": "Fri", "amount": 298.45},
    {"day": "Sat", "amount": 187.30},
    {"day": "Sun", "amount": 145.80},
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(5.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.lightTheme.colorScheme.shadow.withValues(alpha: 0.05),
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
            // Your existing chart content
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Weekly Spending Trend',
                      style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isExpanded = !_isExpanded;
                        });
                      },
                      child: Container(
                        padding: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomIconWidget(
                          iconName: _isExpanded ? 'compress' : 'expand',
                          color: AppTheme.lightTheme.colorScheme.primary,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 3.h),
                // Chart Container
                Container(
                  width: double.infinity,
                  height: _isExpanded ? 40.h : 25.h,
                  child: Semantics(
                    label: "Weekly Spending Bar Chart",
                    child: BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: 350,
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            tooltipRoundedRadius: 8,
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              return BarTooltipItem(
                                '\$${rod.toY.toStringAsFixed(2)}',
                                AppTheme.lightTheme.textTheme.bodySmall!.copyWith(
                                  color: AppTheme.lightTheme.colorScheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                        ),
                        titlesData: FlTitlesData(
                          show: true,
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                if (value.toInt() >= 0 && value.toInt() < spendingData.length) {
                                  return Padding(
                                    padding: EdgeInsets.only(top: 1.h),
                                    child: Text(
                                      spendingData[value.toInt()]["day"],
                                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                              reservedSize: 3.h,
                            ),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 100,
                              getTitlesWidget: (value, meta) {
                                return Text(
                                  '\$${value.toInt()}',
                                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                  ),
                                );
                              },
                              reservedSize: 12.w,
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        barGroups: spendingData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          return BarChartGroupData(
                            x: index,
                            barRods: [
                              BarChartRodData(
                                toY: data["amount"],
                                color: AppTheme.lightTheme.colorScheme.primary,
                                width: 6.w,
                                borderRadius: BorderRadius.circular(4),
                                gradient: LinearGradient(
                                  colors: [
                                    AppTheme.lightTheme.colorScheme.primary,
                                    AppTheme.lightTheme.colorScheme.primaryContainer,
                                  ],
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: 100,
                          getDrawingHorizontalLine: (value) {
                            return FlLine(
                              color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
                              strokeWidth: 1,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 2.h),
                // Summary Stats
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      'Total',
                      '\$${spendingData.fold(0.0, (sum, item) => sum + item["amount"]).toStringAsFixed(2)}',
                      AppTheme.lightTheme.colorScheme.primary,
                    ),
                    _buildStatItem(
                      'Average',
                      '\$${(spendingData.fold(0.0, (sum, item) => sum + item["amount"]) / spendingData.length).toStringAsFixed(2)}',
                      AppTheme.getSuccessColor(),
                    ),
                    _buildStatItem(
                      'Highest',
                      '\$${spendingData.map((item) => item["amount"]).reduce((a, b) => a > b ? a : b).toStringAsFixed(2)}',
                      AppTheme.getWarningColor(),
                    ),
                  ],
                ),
              ],
            ),
            
            // NEW: "Coming Soon" Overlay
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  // Semi-transparent background
                  color: AppTheme.lightTheme.colorScheme.scrim.withOpacity(0.6),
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
                        'Coming Soon',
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

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(color: AppTheme.lightTheme.colorScheme.onSurfaceVariant),
        ),
        SizedBox(height: 0.5.h),
        Text(
          value,
          style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}