import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../core/app_export.dart';

class FullRepaymentTimeframeWidget extends StatefulWidget {
  final Map<String, dynamic>? accountData;

  const FullRepaymentTimeframeWidget({
    Key? key,
    this.accountData,
  }) : super(key: key);

  @override
  State<FullRepaymentTimeframeWidget> createState() => _FullRepaymentTimeframeWidgetState();
}

class _FullRepaymentTimeframeWidgetState extends State<FullRepaymentTimeframeWidget> {
  String _selectedStrategy = 'Minimum Payment';
  
  // Sample data for different payment strategies
  final Map<String, List<FlSpot>> _paymentStrategies = {
    'Minimum Payment': [
      FlSpot(0, 10000),
      FlSpot(6, 9500),
      FlSpot(12, 9000),
      FlSpot(18, 8500),
      FlSpot(24, 8000),
      FlSpot(30, 7500),
      FlSpot(36, 7000),
      FlSpot(42, 6500),
      FlSpot(48, 6000),
      FlSpot(54, 5500),
      FlSpot(60, 5000),
    ],
    'Fixed Amount': [
      FlSpot(0, 10000),
      FlSpot(6, 8500),
      FlSpot(12, 7000),
      FlSpot(18, 5500),
      FlSpot(24, 4000),
      FlSpot(30, 2500),
      FlSpot(36, 1000),
      FlSpot(42, 0),
    ],
    'Avalanche Method': [
      FlSpot(0, 10000),
      FlSpot(6, 8000),
      FlSpot(12, 6000),
      FlSpot(18, 4000),
      FlSpot(24, 2000),
      FlSpot(30, 0),
    ],
    'Snowball Method': [
      FlSpot(0, 10000),
      FlSpot(6, 8200),
      FlSpot(12, 6400),
      FlSpot(18, 4600),
      FlSpot(24, 2800),
      FlSpot(30, 1000),
      FlSpot(36, 0),
    ],
  };

  final List<String> _strategies = [
    'Minimum Payment',
    'Fixed Amount',
    'Avalanche Method',
    'Snowball Method',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.lightTheme.colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Full Repayment Timeframe',
                style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                onPressed: () {
                  _showStrategyInfo(context);
                },
                icon: CustomIconWidget(
                  iconName: 'info',
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
            ],
          ),
          
          SizedBox(height: 1.h),
          
          Text(
            'Compare different payment strategies',
            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
          ),
          
          SizedBox(height: 2.h),
          
          // Strategy Selector
          Container(
            height: 4.h,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _strategies.length,
              itemBuilder: (context, index) {
                final strategy = _strategies[index];
                final isSelected = _selectedStrategy == strategy;
                
                return Padding(
                  padding: EdgeInsets.only(right: 2.w),
                  child: FilterChip(
                    label: Text(
                      strategy,
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedStrategy = strategy;
                      });
                    },
                    backgroundColor: AppTheme.lightTheme.colorScheme.surface,
                    selectedColor: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                    checkmarkColor: AppTheme.lightTheme.colorScheme.primary,
                    side: BorderSide(
                      color: isSelected 
                          ? AppTheme.lightTheme.colorScheme.primary
                          : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                    ),
                  ),
                );
              },
            ),
          ),
          
          SizedBox(height: 3.h),
          
          // Chart
          Container(
            height: 25.h,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: true,
                  horizontalInterval: 2000,
                  verticalInterval: 6,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
                      strokeWidth: 1,
                    );
                  },
                  getDrawingVerticalLine: (value) {
                    return FlLine(
                      color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
                      strokeWidth: 1,
                    );
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: 12,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '${value.toInt()}m',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 2000,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '\$${(value / 1000).toInt()}k',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
                      reservedSize: 40,
                    ),
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border.all(
                    color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                  ),
                ),
                minX: 0,
                maxX: 60,
                minY: 0,
                maxY: 10000,
                lineBarsData: _buildLineBarsData(),
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBgColor: AppTheme.lightTheme.colorScheme.surface,
                    tooltipRoundedRadius: 8,
                    tooltipPadding: EdgeInsets.all(8),
                    tooltipMargin: 8,
                    getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
                      return touchedBarSpots.map((barSpot) {
                        final flLine = barSpot.bar;
                        return LineTooltipItem(
                          '${flLine.color == AppTheme.getSuccessColor() ? _selectedStrategy : "Other Strategy"}\n\$${barSpot.y.toInt()}',
                          AppTheme.lightTheme.textTheme.bodyMedium!,
                        );
                      }).toList();
                    },
                  ),
                ),
              ),
            ),
          ),
          
          SizedBox(height: 2.h),
          
          // Legend
          _buildLegend(),
        ],
      ),
    );
  }

  List<LineChartBarData> _buildLineBarsData() {
    List<LineChartBarData> lineBarsData = [];
    
    // Add selected strategy line
    lineBarsData.add(
      LineChartBarData(
        spots: _paymentStrategies[_selectedStrategy]!,
        isCurved: true,
        gradient: LinearGradient(
          colors: [
            AppTheme.getSuccessColor(),
            AppTheme.getSuccessColor().withValues(alpha: 0.7),
          ],
        ),
        barWidth: 3,
        isStrokeCapRound: true,
        dotData: FlDotData(
          show: true,
          getDotPainter: (spot, percent, barData, index) {
            return FlDotCirclePainter(
              radius: 4,
              color: AppTheme.getSuccessColor(),
              strokeWidth: 2,
              strokeColor: AppTheme.lightTheme.colorScheme.surface,
            );
          },
        ),
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            colors: [
              AppTheme.getSuccessColor().withValues(alpha: 0.3),
              AppTheme.getSuccessColor().withValues(alpha: 0.1),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
    );
    
    // Add other strategies as comparison (dashed lines)
    for (String strategy in _strategies) {
      if (strategy != _selectedStrategy) {
        lineBarsData.add(
          LineChartBarData(
            spots: _paymentStrategies[strategy]!,
            isCurved: true,
            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            barWidth: 1,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            dashArray: [5, 5],
          ),
        );
      }
    }
    
    return lineBarsData;
  }

  Widget _buildLegend() {
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 3,
              decoration: BoxDecoration(
                color: AppTheme.getSuccessColor(),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(width: 2.w),
            Expanded(
              child: Text(
                'Selected Strategy',
                style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 1.h),
        Row(
          children: [
            Container(
              width: 12,
              height: 3,
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(width: 2.w),
            Expanded(
              child: Text(
                'Other Strategies',
                style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showStrategyInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Payment Strategies'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStrategyInfo('Minimum Payment', 'Pay only the minimum required each month. Takes longest to repay.'),
            SizedBox(height: 2.h),
            _buildStrategyInfo('Fixed Amount', 'Pay a consistent amount each month regardless of minimum.'),
            SizedBox(height: 2.h),
            _buildStrategyInfo('Avalanche Method', 'Pay minimum on all debts, then put extra toward highest interest rate debt.'),
            SizedBox(height: 2.h),
            _buildStrategyInfo('Snowball Method', 'Pay minimum on all debts, then put extra toward smallest balance debt.'),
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

  Widget _buildStrategyInfo(String title, String description) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTheme.lightTheme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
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
    );
  }
} 