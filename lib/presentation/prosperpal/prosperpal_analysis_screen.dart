import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../core/app_export.dart';
import '../../core/models/financial_analysis.dart';
import '../../core/services/mock_analysis_service.dart';

class ProsperPalAnalysisScreen extends StatefulWidget {
  final String goal;
  final String strategy;
  final String? preference; // 'faster' | 'affordable'

  const ProsperPalAnalysisScreen({
    super.key,
    required this.goal,
    required this.strategy,
    this.preference,
  });

  @override
  State<ProsperPalAnalysisScreen> createState() => _ProsperPalAnalysisScreenState();
}

class _ProsperPalAnalysisScreenState extends State<ProsperPalAnalysisScreen> {
  FinancialAnalysis? _analysis;
  bool _isLoading = true;
  bool _isLoadingInsights = false;
  List<AnalysisInsight> _insights = [];

  @override
  void initState() {
    super.initState();
    print('🔍 [DEBUG] ProsperPalAnalysisScreen initState called');
    print('🔍 [DEBUG] Goal: "${widget.goal}"');
    print('🔍 [DEBUG] Strategy: "${widget.strategy}"');
    print('🔍 [DEBUG] About to call _loadAnalysis() from initState');
    _loadAnalysis().catchError((error) {
      print('❌ [ERROR] _loadAnalysis() failed in initState: $error');
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh analysis when user returns from other screens (like account management)
    print('🔍 [DEBUG] didChangeDependencies - refreshing analysis data');
    _loadAnalysis();
  }

  Future<void> _loadAnalysis() async {
    print('🔍 [DEBUG] _loadAnalysis started');
    setState(() => _isLoading = true);
    
    try {
      print('🔍 [DEBUG] Creating MockAnalysisService instance');
      final service = MockAnalysisService();
      print('🔍 [DEBUG] Calling generateAnalysis with goal: "${widget.goal}", strategy: "${widget.strategy}"');
      
      final analysis = await service.generateAnalysis(widget.goal, widget.strategy);
      print('🔍 [DEBUG] Analysis generated successfully');
      
      setState(() {
        _analysis = analysis;
        _insights = List<AnalysisInsight>.from(analysis.insights);
        _isLoading = false;
      });

      // Kick off server AI insights
      print('🔍 [DEBUG] About to call _loadAiInsightsFromServer()');
      _loadAiInsightsFromServer();
      print('🔍 [DEBUG] State updated with analysis data');
    } catch (e, stackTrace) {
      print('❌ [ERROR] _loadAnalysis failed: $e');
      print('❌ [ERROR] Stack trace: $stackTrace');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load analysis: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadAiInsightsFromServer() async {
    print('🔥 [DEBUG] _loadAiInsightsFromServer() called');
    final analysis = _analysis;
    if (analysis == null) {
      print('🔥 [DEBUG] Analysis is null, returning early');
      return;
    }
    print('🔥 [DEBUG] Analysis exists, proceeding with server call');
    try {
      setState(() => _isLoadingInsights = true);
      final metrics = analysis.metrics;
      final summary = {
        'totalDebt': (metrics['totalDebt'] as num?)?.toDouble() ?? 0,
        'currentMonthlyPayments': (metrics['monthlyExpenses'] as num?)?.toDouble() ?? 0,
        'recommendedMonthlyPayment': (metrics['monthlyPaymentNeeded'] as num?)?.toDouble() ?? 0,
        'payoffTimeMonths': (metrics['estimatedPayoffTime'] as num?)?.toInt() ?? 0,
        'interestSavingsDollars': (metrics['totalInterestSavings'] as num?)?.toDouble() ?? 0,
        'monthsSaved': (metrics['interestSavingsMonths'] as num?)?.toInt() ?? 0,
      };

      print('🔥 [DEBUG] Calling generateAiInsights with:');
      print('🔥 Goal: ${analysis.goal}');
      print('🔥 Strategy: ${analysis.strategy}');
      print('🔥 Preference: ${widget.preference ?? 'faster'}');
      print('🔥 Summary: $summary');

      final callable = FirebaseFunctions.instance.httpsCallable('generateAiInsights');
      final res = await callable.call({
        'goal': analysis.goal,
        'strategy': analysis.strategy,
        'preference': widget.preference ?? 'faster',
        'summary': summary,
      });

      print('🔥 [DEBUG] Function response: ${res.data}');

      final data = res.data as Map;
      if (data['success'] == true && data['insights'] is List) {
        final List incoming = data['insights'];
        print('🔥 [DEBUG] Parsing ${incoming.length} insights');
        final parsed = incoming.map((e) {
          final m = e as Map;
          final title = (m['title'] ?? '').toString();
          final desc = (m['description'] ?? '').toString();
          final impact = (m['impactScore'] as num?)?.toDouble();
          return AnalysisInsight(
            title: title,
            description: desc,
            type: InsightType.opportunity,
            impactScore: impact,
          );
        }).toList();

        if (mounted) {
          setState(() {
            _insights = parsed.cast<AnalysisInsight>();
            _isLoadingInsights = false;
          });
          print('🔥 [DEBUG] Updated insights in UI: ${_insights.length} items');
        }
      } else {
        print('🔥 [DEBUG] Function call failed or no insights: ${data['message']}');
        if (mounted) setState(() => _isLoadingInsights = false);
      }
    } catch (e) {
      print('🔥 [DEBUG] Error calling generateAiInsights: $e');
      if (mounted) setState(() => _isLoadingInsights = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    print('🔍 [DEBUG] ProsperPalAnalysisScreen build called');
    print('🔍 [DEBUG] _isLoading: $_isLoading');
    print('🔍 [DEBUG] _analysis is null: ${_analysis == null}');
    
    final theme = AppTheme.lightTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Analysis'),
        backgroundColor: const Color(0xFF70A1C0),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnalysis,
            tooltip: 'Refresh Analysis',
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingState(theme)
          : _analysis == null
              ? _buildErrorState(theme)
              : _buildAnalysisContent(theme),
    );
  }

  Widget _buildLoadingState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF70A1C0)),
          SizedBox(height: 2.h),
          Text(
            'Analyzing your financial data...',
            style: theme.textTheme.titleMedium,
          ),
          SizedBox(height: 1.h),
          Text(
            'This may take a few moments',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          SizedBox(height: 2.h),
          Text(
            'Analysis Failed',
            style: theme.textTheme.titleLarge,
          ),
          SizedBox(height: 1.h),
          Text(
            'Unable to generate financial analysis',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          SizedBox(height: 2.h),
          ElevatedButton(
            onPressed: _loadAnalysis,
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisContent(ThemeData theme) {
    print('🔍 [DEBUG] _buildAnalysisContent called');
    final analysis = _analysis!;
    print('🔍 [DEBUG] Analysis data - Goal: "${analysis.goal}", Strategy: "${analysis.strategy}"');
    print('🔍 [DEBUG] Analysis data - Insights: ${analysis.insights.length}, Recommendations: ${analysis.recommendations.length}');
    
    try {
      return SingleChildScrollView(
        padding: EdgeInsets.all(4.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            _buildHeader(theme, analysis),
            SizedBox(height: 3.h),
            
            // Key Metrics
            _buildMetricsSection(theme, analysis),
            SizedBox(height: 3.h),
            
            // Insights
            _buildInsightsSection(theme, analysis),
            SizedBox(height: 3.h),
            
            // Recommendations
            _buildRecommendationsSection(theme, analysis),
            SizedBox(height: 3.h),
            
            // Account Summary
            _buildAccountSummary(theme, analysis),
            SizedBox(height: 2.h),
          ],
        ),
      );
    } catch (e, stackTrace) {
      print('❌ [ERROR] _buildAnalysisContent failed: $e');
      print('❌ [ERROR] Stack trace: $stackTrace');
      return _buildErrorState(theme);
    }
  }

  Widget _buildHeader(ThemeData theme, FinancialAnalysis analysis) {
    print('🔍 [DEBUG] _buildHeader called');
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: const Color(0xFF70A1C0).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF70A1C0).withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics, color: Color(0xFF70A1C0)),
              SizedBox(width: 2.w),
              Expanded(
                child: Text(
                  'AI Financial Analysis',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF70A1C0),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 1.h),
          Text(
            'Goal: ${analysis.goal}',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (analysis.strategy.isNotEmpty) ...[
            SizedBox(height: 0.5.h),
            Text(
              'Strategy: ${analysis.strategy}',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          SizedBox(height: 1.h),
          Text(
            'Generated: ${_formatDateTime(analysis.generatedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsSection(ThemeData theme, FinancialAnalysis analysis) {
    print('🔍 [DEBUG] _buildMetricsSection called');
    final metrics = analysis.metrics;
    print('🔍 [DEBUG] Metrics count: ${metrics.length}');
    if (metrics.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Key Metrics',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 1.5.h),
        _buildMetricsGrid(theme, metrics),
      ],
    );
  }

  Widget _buildMetricsGrid(ThemeData theme, Map<String, dynamic> metrics) {
    // Hide internal-only metrics such as 'interestSavingsMonths'
    final entries = metrics.entries
        .where((e) => e.key != 'interestSavingsMonths')
        .toList();
    final rows = <Widget>[];

    for (int i = 0; i < entries.length; i += 2) {
      final row = <Widget>[];
      row.add(_buildMetricCard(theme, entries[i].key, entries[i].value));
      
      if (i + 1 < entries.length) {
        row.add(SizedBox(width: 2.w));
        row.add(_buildMetricCard(theme, entries[i + 1].key, entries[i + 1].value));
      } else {
        row.add(SizedBox(width: 2.w));
        row.add(const Expanded(child: SizedBox.shrink()));
      }
      
      rows.add(Row(children: row));
      if (i + 2 < entries.length) {
        rows.add(SizedBox(height: 1.5.h));
      }
    }

    return Column(children: rows);
  }

  Widget _buildMetricCard(ThemeData theme, String key, dynamic value) {
    final displayValue = _formatMetricValue(key, value);
    final displayKey = _formatMetricKey(key);

    return Expanded(
      child: Container(
        padding: EdgeInsets.all(3.w),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              displayKey,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 0.5.h),
            Text(
              displayValue,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF70A1C0),
              ),
            ),
            if (key == 'totalInterestSavings') ...[
              SizedBox(height: 0.3.h),
              _interestSavingsCaption(theme, metrics: _analysis?.metrics),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInsightsSection(ThemeData theme, FinancialAnalysis analysis) {
    print('🔍 [DEBUG] _buildInsightsSection called');
    print('🔍 [DEBUG] Insights count: ${_insights.length}');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'AI Insights',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 1.5.h),
        if (_isLoadingInsights)
          _buildAiInsightsLoader(theme)
        else
          ..._insights.map((insight) => _buildInsightCard(theme, insight)),
      ],
    );
  }

  Widget _buildAiInsightsLoader(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 2.w),
          Expanded(
            child: Text('Generating insights…', style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightCard(ThemeData theme, AnalysisInsight insight) {
    final icon = _getInsightIcon(insight.type);
    final color = _getInsightColor(insight.type);

    return Container(
      margin: EdgeInsets.only(bottom: 1.5.h),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          SizedBox(width: 2.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 0.5.h),
                Text(
                  insight.description,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                if (insight.impactScore != null) ...[
                  SizedBox(height: 0.8.h),
                  Row(
                    children: [
                      Text(
                        'Impact: ',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      Text(
                        '${insight.impactScore!.toInt()}/100',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationsSection(ThemeData theme, FinancialAnalysis analysis) {
    print('🔍 [DEBUG] _buildRecommendationsSection called');
    print('🔍 [DEBUG] Recommendations count: ${analysis.recommendations.length}');
    if (analysis.recommendations.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recommendations',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 1.5.h),
        ...analysis.recommendations.map((rec) => _buildRecommendationCard(theme, rec)),
      ],
    );
  }

  Widget _buildRecommendationCard(ThemeData theme, Recommendation rec) {
    final priorityColor = _getPriorityColor(rec.priority);
    final priorityIcon = _getPriorityIcon(rec.priority);

    return Container(
      margin: EdgeInsets.only(bottom: 1.5.h),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: priorityColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(priorityIcon, color: priorityColor, size: 18),
              SizedBox(width: 1.w),
              Text(
                rec.priority.name.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: priorityColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (rec.estimatedSavings != null && rec.estimatedSavings! > 0)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 1.5.w, vertical: 0.5.h),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Save \$${rec.estimatedSavings!.toInt()}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 1.h),
          Text(
            rec.title,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 0.5.h),
          Text(
            rec.description,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          SizedBox(height: 1.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(2.w),
            decoration: BoxDecoration(
              color: const Color(0xFF70A1C0).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              rec.action,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                color: const Color(0xFF70A1C0),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountSummary(ThemeData theme, FinancialAnalysis analysis) {
    print('🔍 [DEBUG] _buildAccountSummary called');
    final userData = analysis.userData;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Account Summary',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 1.5.h),
        _buildAccountCard(theme, 'Credit Cards', userData['creditCards'] as List),
        SizedBox(height: 1.h),
        _buildAccountCard(theme, 'Loans', userData['loans'] as List),
        SizedBox(height: 1.h),
        _buildAccountCard(theme, 'Bank Accounts', userData['bankAccounts'] as List),
      ],
    );
  }

  Widget _buildAccountCard(ThemeData theme, String title, List accounts) {
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 1.h),
          ...accounts.map((account) => _buildAccountItem(theme, account)),
        ],
      ),
    );
  }

  Widget _buildAccountItem(ThemeData theme, Map<String, dynamic> account) {
    final name = account['name'] as String;
    final balance = account['balance'] as double;
    final apr = account['apr'] as double?;
    final limit = account['limit'] as double?;

    return Padding(
      padding: EdgeInsets.only(bottom: 0.8.h),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: theme.textTheme.bodySmall,
            ),
          ),
          Text(
            '\$${balance.toStringAsFixed(2)}',
            style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (apr != null && apr > 0) ...[
            SizedBox(width: 2.w),
            Text(
              '${apr.toStringAsFixed(2)}%',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          if (limit != null && limit > 0) ...[
            SizedBox(width: 2.w),
            Text(
              'limit \$${limit.toInt()}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  // Helper methods
  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.month}/${dateTime.day}/${dateTime.year} at ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  // Helper method to format money values with commas
  String _formatMoneyWithCommas(double value) {
    // Convert to string with 2 decimal places
    String numStr = value.toStringAsFixed(2);
    
    // Split into integer and decimal parts
    List<String> parts = numStr.split('.');
    String integerPart = parts[0];
    String decimalPart = parts[1];
    
    // Add commas to integer part (every 3 digits from right)
    String formattedInteger = '';
    for (int i = 0; i < integerPart.length; i++) {
      if (i > 0 && (integerPart.length - i) % 3 == 0) {
        formattedInteger += ',';
      }
      formattedInteger += integerPart[i];
    }
    
    // Return formatted string
    return '\$$formattedInteger.$decimalPart';
  }

  String _formatMetricKey(String key) {
    switch (key) {
      case 'totalDebt': return 'Total Debt';
      case 'debtToIncomeRatio': return 'Debt-to-Income';
      case 'estimatedPayoffTime': return 'Payoff Time';
      case 'totalInterestSavings': return 'Interest Savings';
      // case 'interestSavingsMonths': return 'Months Saved'; // (hidden; shown as caption under Interest Savings)
      case 'monthlyPaymentNeeded': return 'Recommended Monthly Payment';
      case 'currentSavings': return 'Current Savings';
      case 'targetAmount': return 'Target Amount';
      case 'progress': return 'Progress';
      case 'monthsToTarget': return 'Months to Target';
      case 'monthlyContribution': return 'Monthly Contribution';
      case 'monthlyIncome': return 'Monthly Income';
      case 'monthlyExpenses': return 'Current Monthly Payments';
      case 'surplus': return 'Monthly Surplus';
      case 'savingsRate': return 'Savings Rate';
      case 'potentialSavings': return 'Potential Savings';
      default: return key.replaceAll(RegExp(r'([A-Z])'), ' \$1').trim();
    }
  }

  String _formatMetricValue(String key, dynamic value) {
    // Handle null values (like missing debt-to-income ratio)
    if (value == null) {
      if (key.contains('debtToIncomeRatio') || key.contains('Debt-to-Income')) {
        return 'Add Income to Calculate';
      }
      return 'N/A';
    }
    
    if (value is double) {
      if (key.contains('Ratio') || key.contains('Rate') || key.contains('Progress')) {
        return '${value.toStringAsFixed(1)}%';
      } else if (key == 'totalDebt' || key == 'currentSavings' || 
                 key == 'monthlyPaymentNeeded' || key == 'totalInterestSavings' ||
                 key == 'targetAmount' || key == 'monthlyContribution' || 
                 key == 'monthlyIncome' || key == 'monthlyExpenses' || 
                 key == 'surplus' || key == 'potentialSavings') {
        // Use comma formatting for specific money cases
        return _formatMoneyWithCommas(value);
      } else if (key.contains('Time') || key.contains('Months')) {
        return '${value.toInt()} months';
      }
    }
    return value.toString();
  }

  Widget _interestSavingsCaption(ThemeData theme, {Map<String, dynamic>? metrics}) {
    final months = (metrics?['interestSavingsMonths'] as int?) ?? 0;
    if (months <= 0) return const SizedBox.shrink();
    return Text(
      '$months months sooner',
      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }

  IconData _getInsightIcon(InsightType type) {
    switch (type) {
      case InsightType.positive: return Icons.check_circle;
      case InsightType.warning: return Icons.warning;
      case InsightType.opportunity: return Icons.trending_up;
      case InsightType.risk: return Icons.error;
    }
  }

  Color _getInsightColor(InsightType type) {
    switch (type) {
      case InsightType.positive: return Colors.green;
      case InsightType.warning: return Colors.orange;
      case InsightType.opportunity: return const Color(0xFF70A1C0);
      case InsightType.risk: return Colors.red;
    }
  }

  IconData _getPriorityIcon(Priority priority) {
    switch (priority) {
      case Priority.high: return Icons.priority_high;
      case Priority.medium: return Icons.remove;
      case Priority.low: return Icons.keyboard_arrow_down;
    }
  }

  Color _getPriorityColor(Priority priority) {
    switch (priority) {
      case Priority.high: return Colors.red;
      case Priority.medium: return Colors.orange;
      case Priority.low: return Colors.green;
    }
      }
  }
  