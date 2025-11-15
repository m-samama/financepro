import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';

import '../../../core/app_export.dart';
import '../../../core/services/debt_repayment_calculator.dart';
import '../../account_management/account_management.dart';

/// --- Y-AXIS OVERLAP FIX ---
/// Calculates a dynamic Y-axis interval based on chart pixel height and balance range.
double calculateYAxisInterval({
  required double maxY,
  required double minY,
  required double chartHeightPixels,
}) {
  double range = maxY - minY;
  if (range <= 0) return 1;

  // Aim for 5–8 ticks based on chart height
  double pixelsPerTick = 40.0; // Approx. 40px per Y-axis label
  int desiredTicks = (chartHeightPixels / pixelsPerTick).clamp(3, 8).round();
  double roughStep = range / desiredTicks;

  // Dynamically round to nearest power-of-10 base interval
  double magnitude = pow(10, (log(roughStep) / ln10).floorToDouble()).toDouble();
  double residual = roughStep / magnitude;

  double niceStep;
  if (residual <= 1) {
    niceStep = 1 * magnitude;
  } else if (residual <= 2) {
    niceStep = 2 * magnitude;
  } else if (residual <= 5) {
    niceStep = 5 * magnitude;
  } else {
    niceStep = 10 * magnitude;
  }

  return niceStep;
}

class FullRepaymentTimeframeWidget extends StatefulWidget {
  final Map<String, dynamic>? accountData;
  final List<Map<String, dynamic>>? allCreditCards;

  const FullRepaymentTimeframeWidget({
    Key? key,
    this.accountData,
    this.allCreditCards,
  }) : super(key: key);

  @override
  State<FullRepaymentTimeframeWidget> createState() => _FullRepaymentTimeframeWidgetState();
}

class _FullRepaymentTimeframeWidgetState extends State<FullRepaymentTimeframeWidget> {
  String _selectedStrategy = 'Minimum Payment';
  Map<String, List<FlSpot>> _paymentStrategies = {};
  bool _isCalculating = false;
  
  // Real data from user accounts
  double _currentBalance = 0.0;
  double _annualInterestRate = 0.0;
  double _minimumPayment = 0.0;

  // For multiple credit cards
  Map<String, dynamic>? _selectedCreditCard;
  List<Map<String, dynamic>> _availableCreditCards = [];
  bool _showCombinedView = false; // Toggle between individual and combined view

  // Add these fields to track previous state for comparison
  int _previousCreditCardCount = 0;
  List<String> _previousCreditCardIds = [];

  final List<String> _strategies = [
    'Minimum Payment',
    'Fixed Amount',
    'Avalanche Method',
    'Snowball Method',
  ];

  late List<String> _lineOrder;
  
  // X-axis viewport controls
  double _xWindowMonths = 60; // visible window size in months
  double _xStartMonth = 0;    // start month of the visible window

  @override
  void initState() {
    super.initState();
    _updateLineOrder();
    _setupCreditCardSelection();
    _calculateRepaymentStrategies();
  }

  @override
  void didUpdateWidget(FullRepaymentTimeframeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Check if credit card data has actually changed
    bool dataChanged = _hasDataChanged(oldWidget);
    
    if (dataChanged) {
      print('=== Account data changed in FullRepaymentTimeframeWidget ===');
      print('Old account: ${oldWidget.accountData?['accountName']} (Balance: ${oldWidget.accountData?['currentBalance']})');
      print('New account: ${widget.accountData?['accountName']} (Balance: ${widget.accountData?['currentBalance']})');
      print('Old credit cards count: ${oldWidget.allCreditCards?.length ?? 0}');
      print('New credit cards count: ${widget.allCreditCards?.length ?? 0}');
      print('Previous tracked count: $_previousCreditCardCount');
      print('Current tracked count: ${widget.allCreditCards?.length ?? 0}');
      
      // Update tracking variables
      _updateTrackingVariables();
      
      print('Triggering recalculation...');
      _setupCreditCardSelection();
      _calculateRepaymentStrategies();
      print('=== End account data change ===');
    }
  }

  /// Check if the data has actually changed between widget updates
  bool _hasDataChanged(FullRepaymentTimeframeWidget oldWidget) {
    // Check if the number of credit cards changed
    int oldCount = oldWidget.allCreditCards?.length ?? 0;
    int newCount = widget.allCreditCards?.length ?? 0;
    
    if (oldCount != newCount) {
      print('Credit card count changed: $oldCount -> $newCount');
      return true;
    }
    
    // Check if the credit card IDs changed (for deletions/additions)
    List<String> oldIds = (oldWidget.allCreditCards ?? [])
        .map((card) => card['id']?.toString() ?? card['accountName']?.toString() ?? '')
        .toList();
    List<String> newIds = (widget.allCreditCards ?? [])
        .map((card) => card['id']?.toString() ?? card['accountName']?.toString() ?? '')
        .toList();
    
    if (oldIds.length != newIds.length) {
      print('Credit card ID list length changed: ${oldIds.length} -> ${newIds.length}');
      return true;
    }
    
    // Check if any IDs are different (order doesn't matter)
    Set<String> oldIdSet = Set.from(oldIds);
    Set<String> newIdSet = Set.from(newIds);
    
    if (!oldIdSet.containsAll(newIdSet) || !newIdSet.containsAll(oldIdSet)) {
      print('Credit card IDs changed: $oldIdSet -> $newIdSet');
      return true;
    }
    
    // Check if individual account data changed
    if (oldWidget.accountData != widget.accountData) {
      print('Individual account data changed');
      return true;
    }
    
    // Check if balances changed
    double oldTotalBalance = _calculateTotalBalance(oldWidget.allCreditCards ?? []);
    double newTotalBalance = _calculateTotalBalance(widget.allCreditCards ?? []);
    
    if ((oldTotalBalance - newTotalBalance).abs() > 0.01) {
      print('Total balance changed: $oldTotalBalance -> $newTotalBalance');
      return true;
    }
    
    return false;
  }

  /// Update tracking variables to monitor changes
  void _updateTrackingVariables() {
    _previousCreditCardCount = widget.allCreditCards?.length ?? 0;
    _previousCreditCardIds = (widget.allCreditCards ?? [])
        .map((card) => card['id']?.toString() ?? card['accountName']?.toString() ?? '')
        .toList();
  }

  /// Calculate total balance from a list of credit cards
  double _calculateTotalBalance(List<Map<String, dynamic>> cards) {
    return cards.fold(0.0, (sum, card) {
      return sum + ((card['currentBalance'] as num?)?.toDouble() ?? 0.0);
    });
  }

  void _resetWidgetState() {
    setState(() {
      _currentBalance = 0.0;
      _annualInterestRate = 0.0;
      _minimumPayment = 0.0;
      _paymentStrategies = {};
      _isCalculating = false;
    });
  }

  void _updateLineOrder() {
    // The first line is the selected strategy, the rest are the others in order
    _lineOrder = [_selectedStrategy, ..._strategies.where((s) => s != _selectedStrategy)];
  }

  /// Calculate dynamic font size for chart axes based on screen size and accessibility settings
  /// Returns a font size that smoothly scales from 10sp to 14sp across device sizes
  /// and respects the user's system text size preference for accessibility compliance
  double _calculateAxisFontSize() {
    final screenWidth = MediaQuery.of(context).size.width;
    final textScaleFactor = MediaQuery.of(context).textScaleFactor;
    
    // Define font size range for optimal readability
    const double minFont = 10.0; // Minimum readable size
    const double maxFont = 14.0; // Maximum before crowding
    
    // Continuous scaling: maps screen width (300-1024+) to font size (10-14)
    // Divisor of 4.5 provides smooth scaling across device spectrum
    final double scaledFont = (screenWidth / 4.5).clamp(minFont, maxFont);
    
    // Apply user's accessibility text scale factor
    return scaledFont * textScaleFactor;
  }

  void _calculateRepaymentStrategies() {
    setState(() {
      _isCalculating = true;
    });

    // Get real data from user's accounts
    _loadUserData();

    print('=== Calculating Repayment Strategies ===');
    print('Balance: $_currentBalance');
    print('Interest Rate: $_annualInterestRate%');
    print('Minimum Payment: $_minimumPayment');
    print('Show Combined View: $_showCombinedView');
    print('Available credit cards count: ${_availableCreditCards.length}');

    // Check if we have valid data to calculate
    if (_currentBalance <= 0 || _annualInterestRate <= 0 || _minimumPayment <= 0) {
      print('Invalid data for calculation - setting empty strategies');
      print('Current balance: $_currentBalance, Interest rate: $_annualInterestRate, Min payment: $_minimumPayment');
      setState(() {
        _paymentStrategies = {};
        _isCalculating = false;
      });
      return;
    }

    Map<String, List<RepaymentPoint>> strategies;
    
    if (_showCombinedView && _availableCreditCards.length > 1) {
      // Use combined calculation for multiple credit cards
      strategies = DebtRepaymentCalculator.calculateCombinedRepaymentStrategies(
        creditCards: _availableCreditCards,
        fixedPaymentAmount: _minimumPayment * 1.5,
      );
    } else {
      // Use individual calculation
      strategies = DebtRepaymentCalculator.calculateRepaymentStrategies(
        currentBalance: _currentBalance,
        annualInterestRate: _annualInterestRate,
        minimumPayment: _minimumPayment,
        fixedPaymentAmount: _minimumPayment * 1.5,
      );
    }

    print('Calculated strategies: ${strategies.keys.toList()}');

    // Convert RepaymentPoint to FlSpot for the chart
    Map<String, List<FlSpot>> chartData = {};
    strategies.forEach((strategyName, points) {
      chartData[strategyName] = points.map((point) => 
        FlSpot(point.month.toDouble(), point.balance)
      ).toList();
      print('$strategyName: ${points.length} points, first: ${points.first}, last: ${points.last}');
    });

    print('Chart data keys: ${chartData.keys.toList()}');
    print('=== End Calculating Repayment Strategies ===');

    setState(() {
      _paymentStrategies = chartData;
      _isCalculating = false;
    });
  }

  void _loadUserData() {
    if (_showCombinedView && _availableCreditCards.length > 1) {
      // Use aggregated data for multiple credit cards
      Map<String, dynamic> aggregatedData = DebtRepaymentCalculator.aggregateCreditCards(_availableCreditCards);
      
      print('=== Loading Aggregated Credit Card Data ===');
      print('Total balance: \$${aggregatedData['totalBalance']}');
      print('Weighted interest rate: ${aggregatedData['weightedInterestRate']}%');
      print('Total minimum payment: \$${aggregatedData['totalMinimumPayment']}');
      print('Card count: ${aggregatedData['cardCount']}');
      print('Card names: ${aggregatedData['cardNames']}');
      
      _currentBalance = aggregatedData['totalBalance'];
      _annualInterestRate = aggregatedData['weightedInterestRate'];
      _minimumPayment = aggregatedData['totalMinimumPayment'];
      
      print('Processed aggregated data: Balance=$_currentBalance, Rate=$_annualInterestRate, Payment=$_minimumPayment');
      print('=== End Loading Aggregated Data ===');
    } else if (_selectedCreditCard != null) {
      // Use individual card data
      print('=== Loading Individual Card Data ===');
      print('Account type: ${_selectedCreditCard!['type']}');
      print('Account name: ${_selectedCreditCard!['accountName']}');
      print('Raw account data: $_selectedCreditCard');
      
      _currentBalance = (_selectedCreditCard!['currentBalance'] as num).toDouble();
      
      // Handle different account types
      String accountType = _selectedCreditCard!['type'] as String? ?? '';
      
      if (accountType == 'Credit Card') {
        // Credit cards have minimumPayment and might have interestRate
        _minimumPayment = (_selectedCreditCard!['minimumPayment'] as num?)?.toDouble() ?? 25.0;
        _annualInterestRate = (_selectedCreditCard!['interestRate'] as num?)?.toDouble() ?? 18.99; // Default APR
      } else if (accountType == 'Loan') {
        // Loans have monthlyPayment and interestRate
        _minimumPayment = (_selectedCreditCard!['monthlyPayment'] as num?)?.toDouble() ?? 250.0;
        _annualInterestRate = (_selectedCreditCard!['interestRate'] as num?)?.toDouble() ?? 5.0; // Default loan rate
      } else {
        // Default values for other account types
        _minimumPayment = 0.0;
        _annualInterestRate = 0.0;
      }
      
      print('Processed individual data: Balance=$_currentBalance, Rate=$_annualInterestRate, Payment=$_minimumPayment');
      print('=== End Loading Individual Data ===');
    } else {
      // No account data available - reset widget state
      print('No account data available for repayment calculations - resetting widget state');
      _resetWidgetState();
    }
  }

  /// Calculate dynamic Y-axis range and interval based on actual data values
  Map<String, double> _calculateYAxisRange() {
    if (_paymentStrategies.isEmpty) {
      return {'min': 0, 'max': 1000, 'interval': 200};
    }

    // Find the actual min and max values across all strategies
    double minValue = double.infinity;
    double maxValue = double.negativeInfinity;

    for (List<FlSpot> spots in _paymentStrategies.values) {
      for (FlSpot spot in spots) {
        if (spot.y < minValue) minValue = spot.y;
        if (spot.y > maxValue) maxValue = spot.y;
      }
    }

    // If no valid data, use balance-based fallback
    if (minValue == double.infinity || maxValue == double.negativeInfinity) {
      double fallbackMax = _currentBalance > 0 ? _currentBalance : 1000;
      return {
        'min': 0,
        'max': fallbackMax,
        'interval': _calculateOptimalInterval(fallbackMax)
      };
    }

    // Ensure min is never negative for debt charts
    minValue = max(0, minValue);
    
    // Use the current balance as the maximum (starting point of debt repayment)
    // This prevents extra labels above the actual debt amount
    double adjustedMax = _currentBalance > 0 ? _currentBalance : maxValue;
    double adjustedMin = 0; // Always start from 0 for debt charts
    
    // Calculate optimal interval based on the range
    double optimalInterval = _calculateOptimalInterval(adjustedMax);
    
    // Ensure we have at least 3 and at most 8 tick marks
    int tickCount = (adjustedMax / optimalInterval).round();
    if (tickCount < 3) {
      optimalInterval = adjustedMax / 3;
    } else if (tickCount > 8) {
      optimalInterval = adjustedMax / 8;
    }

    return {
      'min': adjustedMin,
      'max': adjustedMax,
      'interval': optimalInterval
    };
  }

  /// Calculate optimal interval based on value range
  double _calculateOptimalInterval(double maxValue) {
    if (maxValue <= 0) return 100;
    
    // Create clean intervals that divide evenly into the max value
    double baseInterval;
    
    if (maxValue <= 1000) {
      // For values under $1K, use intervals of 100, 200, or 500
      if (maxValue <= 500) {
        baseInterval = 100;
      } else {
        baseInterval = 200;
      }
    } else if (maxValue <= 5000) {
      // For values $1K-$5K, use intervals of 500 or 1000
      baseInterval = maxValue <= 2500 ? 500 : 1000;
    } else if (maxValue <= 10000) {
      // For values $5K-$10K, use intervals of 1000 or 2000
      baseInterval = maxValue <= 7500 ? 1000 : 2000;
    } else if (maxValue <= 50000) {
      // For values $10K-$50K, use intervals of 5000 or 10000
      baseInterval = maxValue <= 25000 ? 5000 : 10000;
    } else {
      // For values over $50K, use larger intervals
      baseInterval = 10000;
    }
    
    // Ensure we have between 3-8 intervals
    int intervalCount = (maxValue / baseInterval).ceil();
    if (intervalCount < 3) {
      baseInterval = maxValue / 3;
    } else if (intervalCount > 8) {
      baseInterval = maxValue / 8;
    }
    
    return baseInterval;
  }

  /// Calculate smart interval that prevents overlapping while showing Y-axis
  double _calculateSmartInterval() {
    Map<String, double> range = _calculateYAxisRange();
    double min = range['min']!;
    double max = range['max']!;
    
    print('=== Calculating Smart Interval ===');
    print('Range: min=$min, max=$max');
    
    // Estimate chart height in pixels (chart container height minus padding)
    double estimatedChartHeight = 200.0; // Approximate chart height in pixels
    
    return calculateYAxisInterval(
      maxY: max,
      minY: min,
      chartHeightPixels: estimatedChartHeight,
    );
  }

  /// Get payoff months (last computed month) for the selected strategy
  int _getPayoffMonths() {
    try {
      final data = _paymentStrategies[_selectedStrategy];
      if (data != null && data.isNotEmpty) {
        return data.last.x.round();
      }
      return _getMaxMonthFromData().round();
    } catch (_) {
      return _getMaxMonthFromData().round();
    }
  }

  /// Display value for payoff where ticks are 6-month steps.
  /// If payoff is under 6 months, show the real months; otherwise show months/6.
  int _getDisplayPayoffValue() {
    final int months = _getPayoffMonths();
    return _formatMonthsForDisplay(months);
  }

  /// Shared month formatting used by payoff text and slider-end label
  int _formatMonthsForDisplay(int months) {
    if (months < 6) return months;
    return (months / 6).round();
  }

  int _toDisplayMonthsFromDouble(double months) {
    final int m = months.round();
    return m < 6 ? m : (m / 6).round();
  }

  /// Get the dynamic maximum X (month) from current strategy data
  double _getMaxMonthFromData() {
    if (_paymentStrategies.isEmpty) return 60;
    double maxMonth = 0;
    for (final spots in _paymentStrategies.values) {
      for (final spot in spots) {
        if (spot.x > maxMonth) {
          maxMonth = spot.x;
        }
      }
    }
    // Fallback to 60 if nothing meaningful
    return maxMonth > 0 ? maxMonth : 60;
  }

  /// Format currency values for Y-axis labels
  String _formatCurrencyForAxis(double value) {
    // Use floor to avoid rounding two nearby ticks to the same label (e.g., 14.9k -> 14k)
    final int floored = value.floor();
    if (floored >= 1000000) {
      final double millions = floored / 1000000;
      // Keep one decimal for readability when under 10M, else no decimals
      return '\$${millions >= 10 ? millions.toStringAsFixed(0) : millions.toStringAsFixed(1)}M';
    }
    if (floored >= 1000) {
      final int thousands = floored ~/ 1000; // integer division
      return '\$${thousands}K';
    }
    return '\$${floored.toString()}';
  }

  /// Format a number with US thousands separators (e.g., 21163 -> 21,163)
  String _formatWithCommas(num value) {
    final String digits = value.round().toString();
    return digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (Match m) => ',',
    );
  }

  /// Estimate width needed for left Y-axis labels so long values (e.g., $21,163) don't wrap
  double _computeLeftAxisLabelWidth(BuildContext context) {
    final range = _calculateYAxisRange();
    final double maxY = range['max'] ?? 0;
    final String topLabel = '\$${maxY.round()}';
    final TextStyle style = AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
          color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
          fontSize: _calculateAxisFontSize(),
        ) ?? const TextStyle(fontSize: 12);

    final TextPainter tp = TextPainter(
      text: TextSpan(text: topLabel, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: 0, maxWidth: double.infinity);

    // Add padding for right alignment breathing room
    return tp.width + 10;
  }

  void _setupCreditCardSelection() {
    print('=== Setting up credit card selection ===');
    print('Widget allCreditCards: ${widget.allCreditCards?.length ?? 0}');
    print('Widget accountData: ${widget.accountData != null}');
    
    if (widget.allCreditCards != null && widget.allCreditCards!.isNotEmpty) {
      _availableCreditCards = List.from(widget.allCreditCards!); // Create a copy
      print('Available credit cards set to: ${_availableCreditCards.length}');
      
      // If multiple cards, default to combined view
      if (_availableCreditCards.length > 1) {
        print('Multiple cards detected, setting combined view');
        _showCombinedView = true;
        _selectedCreditCard = null; // Will use aggregated data
      } else {
        print('Single card detected, setting individual view');
        _showCombinedView = false;
        _selectedCreditCard = _availableCreditCards.first;
      }
    } else {
      print('No allCreditCards, using accountData');
      _selectedCreditCard = widget.accountData;
      _availableCreditCards = widget.accountData != null ? [widget.accountData!] : [];
      _showCombinedView = false;
    }
    
    // Update tracking variables
    _updateTrackingVariables();
    
    print('Final setup: Available cards: ${_availableCreditCards.length}, Combined view: $_showCombinedView');
    print('=== End setting up credit card selection ===');
  }

  @override
  Widget build(BuildContext context) {
    // Update line order when strategy changes
    _updateLineOrder();
    // Determine current x-range based on slider window
    final double maxMonths = _getMaxMonthFromData();
    final double maxStart = (maxMonths - _xWindowMonths).clamp(0.0, double.infinity);
    // Snap to 6-month ticks and clamp
    final double snappedStart = (_xStartMonth / 6).round() * 6.0;
    final double xStart = snappedStart.clamp(0.0, maxStart);
    final double xMin = xStart;
    final double xMax = (xStart + _xWindowMonths).clamp(0.0, maxMonths);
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Credit Card Payment Timeline',
                      style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_availableCreditCards.isNotEmpty)
                      _availableCreditCards.length > 1
                          ? Row(
                              children: [
                                // Toggle between individual and combined view
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _showCombinedView = !_showCombinedView;
                                      if (!_showCombinedView) {
                                        _selectedCreditCard = _availableCreditCards.first;
                                      } else {
                                        _selectedCreditCard = null;
                                      }
                                    });
                                    _calculateRepaymentStrategies();
                                  },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                                    decoration: BoxDecoration(
                                      color: _showCombinedView 
                                          ? AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2)
                                          : AppTheme.lightTheme.colorScheme.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppTheme.lightTheme.colorScheme.primary,
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      _showCombinedView ? 'Combined' : 'Individual',
                                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                        color: AppTheme.lightTheme.colorScheme.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 2.w),
                                // Show current selection
                                Expanded(
                                  child: Text(
                                    _showCombinedView 
                                        ? '${_availableCreditCards.length} Cards Combined'
                                        : _selectedCreditCard?['accountName'] ?? '',
                                    style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              _selectedCreditCard?['accountName'] ?? '',
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                  ],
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
          
          SizedBox(height: 0.5.h),
          // Payoff summary under the title and selection row
          Text(
            '${_getDisplayPayoffValue()} months left',
            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 1.5.h),
          
          Text(
            'Compare different payment strategies',
            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
          ),
          
          SizedBox(height: 2.h),
          
          // Strategy Selector
          Container(
            height: 8.5.h,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _strategies.length,
              itemBuilder: (context, index) {
                final strategy = _strategies[index];
                final isSelected = _selectedStrategy == strategy;
                
                return Padding(
                  padding: EdgeInsets.only(right: 5.5.w),
                  child: FilterChip(
                    label: Text(
                      strategy,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedStrategy = strategy;
                      });
                      _updateLineOrder();
                    },
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.8.h),
                    backgroundColor: AppTheme.lightTheme.colorScheme.surface,
                    selectedColor: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                    checkmarkColor: AppTheme.lightTheme.colorScheme.primary,
                    side: BorderSide(
                      color: isSelected 
                          ? AppTheme.lightTheme.colorScheme.primary
                          : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                      width: isSelected ? 1.5 : 1.0,
                    ),
                    elevation: isSelected ? 2 : 0,
                    shadowColor: isSelected 
                        ? AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.3)
                        : Colors.transparent,
                  ),
                );
              },
            ),
          ),
          
          SizedBox(height: 3.h),
          
          // Chart
          Container(
            height: 25.h,
            child: _isCalculating
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          color: AppTheme.lightTheme.colorScheme.primary,
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          'Calculating repayment strategies...',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : _paymentStrategies.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CustomIconWidget(
                              iconName: 'account_balance',
                              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              size: 48,
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              'No Debt Account Data Available',
                              style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 1.h),
                            Text(
                              'Add credit card or loan accounts to see\ncombined repayment strategies',
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: 3.h),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => AccountManagement(
                                      onAccountCreated: () {
                                        // Force widget to recalculate when returning
                                        _calculateRepaymentStrategies();
                                      },
                                      onAccountDeleted: () {
                                        // Force widget to recalculate when returning
                                        _calculateRepaymentStrategies();
                                      },
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.lightTheme.colorScheme.primary,
                                foregroundColor: AppTheme.lightTheme.colorScheme.onPrimary,
                              ),
                              child: Text('Add Account'),
                            ),
                          ],
                        ),
                      )
                    : LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: true,
                  horizontalInterval: _calculateSmartInterval(),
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
                      reservedSize: 30 + (_calculateAxisFontSize() - 10),
                      interval: 6,
                      getTitlesWidget: (value, meta) {
                        // Map ticks at 0,6,12,18,... to 0,1,2,3,... for display (6-month buckets)
                        final int bucket = (value / 6).round();
                        final String label = '$bucket';
                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          child: Text(
                            label,
                            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              fontSize: _calculateAxisFontSize(),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: _calculateSmartInterval(),
                      getTitlesWidget: (value, meta) {
                        // The top-most value is the max value of the axis.
                        final bool isTopLabel = value == meta.max;
                        // The calculated interval for the axis.
                        final double interval = meta.appliedInterval;

                        // When the balance is positive, we apply custom label logic.
                        if (_currentBalance > 0) {
                          // Prevent a label from drawing if it's too close to the top (max value),
                          // unless it's the top label itself.
                          if (!isTopLabel && meta.max - value < interval / 1.5) {
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              child: const Text(''),
                            );
                          }
                        }

                        final String text = (isTopLabel && _currentBalance > 0)
                            ? '\$${_formatWithCommas(_currentBalance)}'
                            : _formatCurrencyForAxis(value);

                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          child: Container(
                            constraints: BoxConstraints(maxWidth: _computeLeftAxisLabelWidth(context)),
                            child: Text(
                              text,
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                                fontSize: _calculateAxisFontSize(),
                              ),
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.visible,
                            ),
                          ),
                        );
                      },
                      reservedSize: _computeLeftAxisLabelWidth(context) + 4,
                    ),
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border.all(
                    color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                  ),
                ),
                minX: xMin,
                maxX: xMax,
                minY: _calculateYAxisRange()['min'],
                maxY: _calculateYAxisRange()['max'],
                lineBarsData: _buildLineBarsData(),
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (touchedSpot) => AppTheme.lightTheme.colorScheme.surface,
                    tooltipRoundedRadius: 8,
                    tooltipPadding: EdgeInsets.all(8),
                    tooltipMargin: 8,
                    getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
                      return touchedBarSpots.map((barSpot) {
                        // Use the index of the bar to get the correct strategy name
                        final strategyName = _lineOrder[barSpot.barIndex];
                        return LineTooltipItem(
                          '$strategyName\n\$${barSpot.y.toInt()}',
                          AppTheme.lightTheme.textTheme.bodyMedium!,
                        );
                      }).toList();
                    },
                  ),
                ),
              ),
            ),
          ),
          
          // X-axis label indicator positioned below chart, aligned with axis
          Padding(
            padding: EdgeInsets.only(left: 12.w, top: 0.5.h),
            child: Text(
              'Month',
              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                fontSize: _calculateAxisFontSize() * 0.9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          
          SizedBox(height: 2.h),
          
          // X-axis viewport slider (only show when data spans beyond window)
          if (maxMonths > _xWindowMonths) ...[
            SizedBox(height: 1.h),
            Row(
              children: [
                // Left label
                Text(
                  '0',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    fontSize: _calculateAxisFontSize(),
                  ),
                ),
                SizedBox(width: 2.w),
                Expanded(
                  child: Slider(
                    min: 0,
                    max: (maxMonths - _xWindowMonths).clamp(0.0, double.infinity),
                    divisions: ((maxMonths - _xWindowMonths) / 6).floor().clamp(0, 1000),
                    value: xStart,
                    onChanged: (value) {
                      final double snapped = (value / 6).round() * 6.0;
                      setState(() {
                        _xStartMonth = snapped;
                      });
                    },
                  ),
                ),
                SizedBox(width: 2.w),
                // Right label reflects last computed month (formatted like payoff)
                Text(
                  '${_formatMonthsForDisplay(maxMonths.round())}',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                    fontSize: _calculateAxisFontSize(),
                  ),
                ),
              ],
            ),
          ],
          
          // Legend
          _buildLegend(),
        ],
      ),
    );
  }

  List<LineChartBarData> _buildLineBarsData() {
    List<LineChartBarData> lineBarsData = [];
    
    print('Building line bars data...');
    print('Payment strategies keys: ${_paymentStrategies.keys.toList()}');
    print('Selected strategy: $_selectedStrategy');
    
    // Check if selected strategy data exists
    if (!_paymentStrategies.containsKey(_selectedStrategy) || _paymentStrategies[_selectedStrategy]!.isEmpty) {
      print('Selected strategy data not available: $_selectedStrategy');
      return lineBarsData;
    }
    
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
      if (strategy != _selectedStrategy && _paymentStrategies.containsKey(strategy) && _paymentStrategies[strategy]!.isNotEmpty) {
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
    
    print('Built ${lineBarsData.length} line bars');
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