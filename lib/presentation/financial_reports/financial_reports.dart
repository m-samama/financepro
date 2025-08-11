import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/services/account_storage_service.dart';
import '../../core/services/interest_amount.dart';
import './widgets/chart_container_widget.dart';
import './widgets/export_options_widget.dart';
import './widgets/summary_card_widget.dart';

class FinancialReports extends StatefulWidget {
  const FinancialReports({super.key});

  @override
  State<FinancialReports> createState() => _FinancialReportsState();
}

class _FinancialReportsState extends State<FinancialReports>
    with TickerProviderStateMixin {
  late TabController _tabController;
  int _selectedTimeIndex = 0;
  int _selectedChartIndex = 0;
  bool _isLoading = false;

  // Live data sourced from saved accounts
  List<Map<String, dynamic>> _debtAccounts = [];
  double _totalMonthlyExpenses = 0.0;
  double _totalMonthlyInterest = 0.0;

  final List<String> _timePeriods = ['Monthly', 'Quarterly', 'Yearly'];
  final List<String> _chartTypes = [
    'Category Breakdown',
    'Monthly Trends',
    'Account Comparison',
    'Interest Analysis'
  ];

  // Mock data for financial reports (excluding Interest Paid which is dynamic)
  final List<Map<String, dynamic>> _summaryData = [
    {
      "title": "Debt Reduction",
      "amount": "\$1,850.00",
      "change": "+15.3%",
      "isPositive": true,
      "icon": "trending_up"
    },
    {
      "title": "Total Income",
      "amount": "+\$3200.00",
      "change": "+5.1%",
      "isPositive": true,
      "icon": "assessment"
    }
  ];

  final List<Map<String, dynamic>> _categoryData = [
    {"category": "Housing", "amount": 1850.0, "color": "0xFF1B365D"},
    {"category": "Food", "amount": 680.0, "color": "0xFF2E5984"},
    {"category": "Transportation", "amount": 520.0, "color": "0xFF00A86B"},
    {"category": "Utilities", "amount": 340.0, "color": "0xFFFF6B35"},
    {"category": "Entertainment", "amount": 280.0, "color": "0xFFD32F2F"},
    {"category": "Healthcare", "amount": 220.0, "color": "0xFF666666"},
    {"category": "Shopping", "amount": 360.0, "color": "0xFF999999"}
  ];

  final List<Map<String, dynamic>> _monthlyTrends = [
    {"month": "Jan", "expenses": 3800.0, "income": 5200.0},
    {"month": "Feb", "expenses": 4100.0, "income": 5200.0},
    {"month": "Mar", "expenses": 3950.0, "income": 5400.0},
    {"month": "Apr", "expenses": 4250.0, "income": 5200.0},
    {"month": "May", "expenses": 3850.0, "income": 5600.0},
    {"month": "Jun", "expenses": 4150.0, "income": 5200.0}
  ];

  final List<Map<String, dynamic>> _accountComparison = [
    {"account": "Navy Fed CC", "balance": 2850.0, "limit": 5000.0},
    {"account": "USAA Credit", "balance": 1650.0, "limit": 3000.0},
    {"account": "Chase Sapphire", "balance": 980.0, "limit": 2500.0},
    {"account": "Discover", "balance": 1250.0, "limit": 2000.0},
    {"account": "Alaska Air", "balance": 450.0, "limit": 1500.0}
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this, initialIndex: 3);
    // Load account-driven metrics after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDebtAccountsData();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(seconds: 2));

    await _loadDebtAccountsData();

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _loadDebtAccountsData() async {
    try {
      final creditCards = await AccountStorageService.getAccountsByType('Credit Card');
      final loans = await AccountStorageService.getAccountsByType('Loan');
      final allDebt = [...creditCards, ...loans];

      final totalMonthlyExpenses = _calculateTotalMonthlyExpenses(allDebt);
      final totalMonthlyInterest = InterestAmount.totalMonthlyInterest(allDebt);

      if (!mounted) return;
      setState(() {
        _debtAccounts = allDebt;
        _totalMonthlyExpenses = totalMonthlyExpenses;
        _totalMonthlyInterest = totalMonthlyInterest;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _debtAccounts = [];
        _totalMonthlyExpenses = 0.0;
        _totalMonthlyInterest = 0.0;
      });
    }
  }

  double _calculateTotalMonthlyExpenses(List<Map<String, dynamic>> accounts) {
    double total = 0.0;
    for (final account in accounts) {
      final type = (account['type'] as String?) ?? '';
      if (type == 'Credit Card') {
        total += (account['minimumPayment'] as num?)?.toDouble() ?? 0.0;
      } else if (type == 'Loan') {
        total += (account['monthlyPayment'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return total;
  }

  // Calculate data for different time periods
  double _calculateTimePeriodExpenses(double monthlyAmount) {
    switch (_selectedTimeIndex) {
      case 0: // Monthly
        return monthlyAmount;
      case 1: // Quarterly
        return monthlyAmount * 3;
      case 2: // Yearly
        return monthlyAmount * 12;
      default:
        return monthlyAmount;
    }
  }

  double _calculateTimePeriodInterest(double monthlyInterest) {
    switch (_selectedTimeIndex) {
      case 0: // Monthly
        return monthlyInterest;
      case 1: // Quarterly
        return monthlyInterest * 3;
      case 2: // Yearly
        return monthlyInterest * 12;
      default:
        return monthlyInterest;
    }
  }

  void _showExportOptions() {
    showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (context) => ExportOptionsWidget(
            onExportPdf: () => _exportReport('PDF'),
            onExportCsv: () => _exportReport('CSV'),
            onExportImages: () => _exportReport('Images')));
  }

  void _exportReport(String format) {
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Exporting report as $format...'),
        backgroundColor: AppTheme.lightTheme.primaryColor));
  }

  void _showFilterOptions() {
    showDialog(
        context: context,
        builder: (context) => AlertDialog(
                title: Text('Filter Options',
                    style: AppTheme.lightTheme.textTheme.titleLarge),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  ListTile(
                      leading: CustomIconWidget(
                          iconName: 'account_balance',
                          color: AppTheme.lightTheme.primaryColor,
                          size: 24),
                      title: const Text('All Accounts'),
                      onTap: () => Navigator.pop(context)),
                  ListTile(
                      leading: CustomIconWidget(
                          iconName: 'category',
                          color: AppTheme.lightTheme.primaryColor,
                          size: 24),
                      title: const Text('Specific Categories'),
                      onTap: () => Navigator.pop(context)),
                  ListTile(
                      leading: CustomIconWidget(
                          iconName: 'date_range',
                          color: AppTheme.lightTheme.primaryColor,
                          size: 24),
                      title: const Text('Date Range'),
                      onTap: () => Navigator.pop(context)),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Apply')),
                ]));
  }

  Widget _buildTimePeriodSelector() {
    return Container(
        margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
        decoration: BoxDecoration(
            color: AppTheme.lightTheme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: AppTheme.lightTheme.colorScheme.outline, width: 1)),
        child: Row(
            children: _timePeriods.asMap().entries.map((entry) {
          final index = entry.key;
          final period = entry.value;
          final isSelected = _selectedTimeIndex == index;

          return Expanded(
              child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedTimeIndex = index;
                    });
                    // Trigger rebuild to update charts and summary cards
                    setState(() {});
                  },
                  child: Container(
                      padding: EdgeInsets.symmetric(vertical: 1.5.h),
                      decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF70A1C0)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(period,
                          textAlign: TextAlign.center,
                          style: AppTheme.lightTheme.textTheme.labelLarge
                              ?.copyWith(
                                  color:
                                      isSelected
                                          ? AppTheme
                                              .lightTheme.colorScheme.onPrimary
                                          : AppTheme
                                              .lightTheme.colorScheme.onSurface,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400)))));
        }).toList()));
  }

  Widget _buildSummaryCards() {
    // Calculate time period adjusted amounts
    final timePeriodExpenses = _calculateTimePeriodExpenses(_totalMonthlyExpenses);
    final timePeriodInterest = _calculateTimePeriodInterest(_totalMonthlyInterest);
    
    // Build dynamic cards for Total Expenses and Interest Paid, then append the remaining mock cards
    final runtimeSummary = <Map<String, dynamic>>[
      {
        "title": "Total Expenses",
        "amount": _formatCurrencyWithCommas(timePeriodExpenses),
        "change": "", // could be computed later
        "isPositive": true,
        "icon": "account_balance_wallet",
      },
      {
        "title": "Interest Paid",
        "amount": _formatCurrencyWithCommas(timePeriodInterest),
        "change": "", // could be computed later
        "isPositive": true,
        "icon": "trending_down",
      },
      // Temporarily hide Total Income and Debt Reduction cards
      ..._summaryData
          .where((e) {
            final title = (e['title'] as String);
            return title != 'Total Income' && title != 'Debt Reduction';
          })
          .map((e) => {...e}),
    ];

    return SizedBox(
        height: 19.h,
        child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            itemCount: runtimeSummary.length,
            itemBuilder: (context, index) {
              final data = runtimeSummary[index];
              return SummaryCardWidget(
                  title: data["title"] as String,
                  amount: data["amount"] as String,
                  change: data["change"] as String,
                  isPositive: data["isPositive"] as bool,
                  iconName: data["icon"] as String);
            }));
  }

  Widget _buildChartTypeSelector() {
    return SizedBox(
        height: 6.h,
        child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            itemCount: _chartTypes.length,
            itemBuilder: (context, index) {
              final isSelected = _selectedChartIndex == index;
              return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedChartIndex = index;
                    });
                  },
                  child: Container(
                      margin: EdgeInsets.only(right: 3.w),
                      padding:
                          EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                      decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF70A1C0)
                              : AppTheme.lightTheme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF70A1C0)
                                  : AppTheme.lightTheme.colorScheme.outline)),
                      child: Text(_chartTypes[index],
                          style: AppTheme.lightTheme.textTheme.labelMedium
                              ?.copyWith(
                                  color: isSelected
                                      ? AppTheme
                                          .lightTheme.colorScheme.onPrimary
                                      : AppTheme
                                          .lightTheme.colorScheme.onSurface,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400))));
            }));
  }

  Widget _buildCurrentChart() {
    switch (_selectedChartIndex) {
      case 0:
        return _buildCategoryBreakdownChart();
      case 1:
        return _buildMonthlyTrendsChart();
      case 2:
        return _buildAccountComparisonChart();
      case 3:
        return _buildInterestAnalysisChart();
      default:
        return _buildCategoryBreakdownChart();
    }
  }

  Widget _buildCategoryBreakdownChart() {
    return ChartContainerWidget(
      title: 'Spending by Category',
      child: Stack(
        children: [
          PieChart(
            PieChartData(
              sections: _categoryData.map((data) {
                final value = data["amount"] as double;
                final total = _categoryData.fold<double>(
                    0, (sum, item) => sum + (item["amount"] as double));
                final percentage = (value / total * 100);

                return PieChartSectionData(
                  value: value,
                  title: '${percentage.toStringAsFixed(1)}%',
                  color: Color(int.parse(data["color"] as String)),
                  radius: 15.w,
                  titleStyle: AppTheme.lightTheme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList(),
              sectionsSpace: 2,
              centerSpaceRadius: 8.w,
              startDegreeOffset: -90,
            ),
          ),
          // Coming Soon overlay (matches dashboard style)
          Positioned.fill(
            child: Container(
              color: AppTheme.lightTheme.colorScheme.scrim.withOpacity(0.3),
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
    );
  }

  Widget _buildMonthlyTrendsChart() {
    return ChartContainerWidget(
      title: 'Monthly Expense Trends',
      child: Stack(
        children: [
          // The actual chart
          LineChart(
            LineChartData(
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 1000,
                getDrawingHorizontalLine: (value) {
                  return FlLine(
                    color: AppTheme.lightTheme.colorScheme.outline
                        .withValues(alpha: 0.3),
                    strokeWidth: 1,
                  );
                },
              ),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 12.w,
                    getTitlesWidget: (value, meta) {
                      return Text(
                        '\$${(value / 1000).toStringAsFixed(0)}k',
                        style: AppTheme.lightTheme.textTheme.labelSmall,
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index >= 0 && index < _monthlyTrends.length) {
                        return Text(
                          _monthlyTrends[index]["month"] as String,
                          style: AppTheme.lightTheme.textTheme.labelSmall,
                        );
                      }
                      return const Text('');
                    },
                  ),
                ),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: _monthlyTrends.asMap().entries.map((entry) {
                    return FlSpot(
                      entry.key.toDouble(),
                      entry.value["expenses"] as double,
                    );
                  }).toList(),
                  isCurved: true,
                  color: AppTheme.lightTheme.primaryColor,
                  barWidth: 3,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      return FlDotCirclePainter(
                        radius: 4,
                        color: AppTheme.lightTheme.primaryColor,
                        strokeWidth: 2,
                        strokeColor: Colors.white,
                      );
                    },
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppTheme.lightTheme.primaryColor.withValues(alpha: 0.1),
                  ),
                ),
              ],
              minY: 0,
              maxY: 6000,
            ),
          ),
          // Coming Soon overlay
          Positioned.fill(
            child: Container(
              color: AppTheme.lightTheme.colorScheme.scrim.withOpacity(0.3),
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
    );
  }

 Widget _buildAccountComparisonChart() {
  return ChartContainerWidget(
    title: 'Account Balance Comparison',
    child: Stack(
      children: [
        // The actual chart
        BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: 5000,
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final account = _accountComparison[group.x.toInt()];
                  return BarTooltipItem(
                    '${account["account"]}\n\$${rod.toY.toStringAsFixed(0)}',
                    AppTheme.lightTheme.textTheme.labelSmall
                            ?.copyWith(color: Colors.white) ??
                        const TextStyle(color: Colors.white),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 12.w,
                  getTitlesWidget: (value, meta) {
                    return Text(
                      '\$${(value / 1000).toStringAsFixed(0)}k',
                      style: AppTheme.lightTheme.textTheme.labelSmall,
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index >= 0 && index < _accountComparison.length) {
                      final account = _accountComparison[index]["account"] as String;
                      return Padding(
                        padding: EdgeInsets.only(top: 1.h),
                        child: Text(
                          account.split(' ')[0],
                          style: AppTheme.lightTheme.textTheme.labelSmall,
                        ),
                      );
                    }
                    return const Text('');
                  },
                ),
              ),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            barGroups: _accountComparison.asMap().entries.map((entry) {
              final index = entry.key;
              final data = entry.value;
              return BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: data["balance"] as double,
                    color: AppTheme.lightTheme.primaryColor,
                    width: 6.w,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              );
            }).toList(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 1000,
              getDrawingHorizontalLine: (value) {
                return FlLine(
                  color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                  strokeWidth: 1,
                );
              },
            ),
          ),
        ),
        // Coming Soon overlay
        Positioned.fill(
          child: Container(
            color: AppTheme.lightTheme.colorScheme.scrim.withOpacity(0.3),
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
  );
}

Widget _buildInterestAnalysisChart() {
  // Base monthly interest data
  final baseInterestData = [
    {"month": "Jan", "interest": 245.0},
    {"month": "Feb", "interest": 289.0},
    {"month": "Mar", "interest": 312.0},
    {"month": "Apr", "interest": 298.0},
    {"month": "May", "interest": 267.0},
    {"month": "Jun", "interest": 234.0},
  ];

  // Apply time period multiplier to interest data
  final interestData = baseInterestData.map((data) {
    final baseInterest = data["interest"] as double;
    final adjustedInterest = _calculateTimePeriodInterest(baseInterest);
    return {"month": data["month"], "interest": adjustedInterest};
  }).toList();

  return ChartContainerWidget(
    title: 'Interest Payments Analysis',
    child: Stack(
      children: [
        // The actual chart
        BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: 400,
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final month = interestData[group.x.toInt()]["month"];
                  return BarTooltipItem(
                    '$month\n\$${rod.toY.toStringAsFixed(0)}',
                    AppTheme.lightTheme.textTheme.labelSmall
                            ?.copyWith(color: Colors.white) ??
                        const TextStyle(color: Colors.white),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 12.w,
                  getTitlesWidget: (value, meta) {
                    return Text(
                      '\$${value.toStringAsFixed(0)}',
                      style: AppTheme.lightTheme.textTheme.labelSmall,
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index >= 0 && index < interestData.length) {
                      return Text(
                        interestData[index]["month"] as String,
                        style: AppTheme.lightTheme.textTheme.labelSmall,
                      );
                    }
                    return const Text('');
                  },
                ),
              ),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            barGroups: interestData.asMap().entries.map((entry) {
              final index = entry.key;
              final data = entry.value;
              return BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: data["interest"] as double,
                    color: AppTheme.warningLight,
                    width: 6.w,
                    borderRadius: BorderRadius.circular(4),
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
                  color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                  strokeWidth: 1,
                );
              },
            ),
          ),
        ),
        // Coming Soon overlay
        Positioned.fill(
          child: Container(
            color: AppTheme.lightTheme.colorScheme.scrim.withOpacity(0.3),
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
  );
}


// Local currency formatter matching dashboard formatting
String _formatCurrencyWithCommas(num value) {
  final String digits = value.toStringAsFixed(2);
  final parts = digits.split('.');
  final intPart = parts[0];
  final fracPart = parts.length > 1 ? parts[1] : '00';
  final withCommas = intPart.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (m) => ',',
  );
  return '\$' + withCommas + '.' + fracPart;
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Financial Reports',
          style: AppTheme.lightTheme.appBarTheme.titleTextStyle,
        ),
        backgroundColor: const Color(0xFF70A1C0),
        foregroundColor: AppTheme.lightTheme.appBarTheme.foregroundColor,
        elevation: AppTheme.lightTheme.appBarTheme.elevation,
        actions: [
          // IconButton(
          //   onPressed: _showFilterOptions,
          //   icon: CustomIconWidget(
          //     iconName: 'filter_list',
          //     color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
          //     size: 24,
          //   ),
          // ),
          // IconButton(
          //   onPressed: _showExportOptions,
          //   icon: CustomIconWidget(
          //     iconName: 'share',
          //     color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
          //     size: 24,
          //   ),
          // ),
        ],
        // bottom: TabBar(
        //   controller: _tabController,
        //   tabs: [
        //     Tab(
        //       icon: CustomIconWidget(
        //         iconName: 'dashboard',
        //         color: _tabController.index == 0
        //             ? AppTheme.lightTheme.primaryColor
        //             : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        //         size: 20,
        //       ),
        //       text: 'Dashboard',
        //     ),
        //     Tab(
        //       icon: CustomIconWidget(
        //         iconName: 'account_balance',
        //         color: _tabController.index == 1
        //             ? AppTheme.lightTheme.primaryColor
        //             : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        //         size: 20,
        //       ),
        //       text: 'Accounts',
        //     ),
        //     Tab(
        //       icon: CustomIconWidget(
        //         iconName: 'add_circle',
        //         color: _tabController.index == 2
        //             ? AppTheme.lightTheme.primaryColor
        //             : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        //         size: 20,
        //       ),
        //       text: 'Add',
        //     ),
        //     Tab(
        //       icon: CustomIconWidget(
        //         iconName: 'assessment',
        //         color: _tabController.index == 3
        //             ? AppTheme.lightTheme.primaryColor
        //             : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        //         size: 20,
        //       ),
        //       text: 'Reports',
        //     ),
        //     Tab(
        //       icon: CustomIconWidget(
        //         iconName: 'settings',
        //         color: _tabController.index == 4
        //             ? AppTheme.lightTheme.primaryColor
        //             : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
        //         size: 20,
        //       ),
        //       text: 'Settings',
        //     ),
        //   ],
        //   onTap: (index) {
        //     switch (index) {
        //       case 0:
        //         Navigator.pushNamed(context, '/dashboard');
        //         break;
        //       case 1:
        //         Navigator.pushNamed(context, '/account-management');
        //         break;
        //       case 2:
        //         Navigator.pushNamed(context, '/add-transaction');
        //         break;
        //       case 3:
        //         // Current screen - do nothing
        //         break;
        //       case 4:
        //         Navigator.pushNamed(context, '/settings');
        //         break;
        //     }
        //   },
        // ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshData,
          color: AppTheme.lightTheme.primaryColor,
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.lightTheme.primaryColor,
                  ),
                )
              : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 2.h),
                      _buildTimePeriodSelector(),
                      SizedBox(height: 2.h),
                      _buildSummaryCards(),
                      SizedBox(height: 3.h),
                      _buildChartTypeSelector(),
                      SizedBox(height: 2.h),
                      _buildCurrentChart(),
                      SizedBox(height: 4.h),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
