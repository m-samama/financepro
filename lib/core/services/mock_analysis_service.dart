import '../../core/models/financial_analysis.dart';
import 'financial_data_service.dart';

class MockAnalysisService {
  static final MockAnalysisService _instance = MockAnalysisService._internal();
  factory MockAnalysisService() => _instance;
  MockAnalysisService._internal();

  Future<FinancialAnalysis> generateAnalysis(String goal, String strategy) async {
    print('🔍 [DEBUG] MockAnalysisService.generateAnalysis called');
    print('🔍 [DEBUG] Goal: "$goal"');
    print('🔍 [DEBUG] Strategy: "$strategy"');
    
    try {
      // Simulate API delay
      print('🔍 [DEBUG] Starting 2-second delay simulation');
      await Future.delayed(const Duration(seconds: 2));
      print('🔍 [DEBUG] Delay completed');

      // Get real user data from FinancialDataService
      print('🔍 [DEBUG] Getting real user financial data');
      final financialDataService = FinancialDataService();
      final realUserData = await financialDataService.getUserFinancialData();
      print('🔍 [DEBUG] Real user data retrieved: ${realUserData.keys}');
      
      // Merge real data with mock fallbacks
      final userData = _mergeRealDataWithMockFallbacks(realUserData);
      print('🔍 [DEBUG] Final user data prepared: ${userData.keys}');
      
      // Generate analysis based on goal and strategy
      print('🔍 [DEBUG] Generating insights');
      final insights = _generateInsights(goal, strategy, userData);
      print('🔍 [DEBUG] Generated ${insights.length} insights');
      
      print('🔍 [DEBUG] Generating recommendations');
      final recommendations = _generateRecommendations(goal, strategy, userData);
      print('🔍 [DEBUG] Generated ${recommendations.length} recommendations');
      
      // Compute payoff months using the same logic as the repayment timeline
      print('🔍 [DEBUG] Computing payoff months for strategy: "$strategy"');
      final payoffMonths = await financialDataService.getPayoffMonthsForStrategy(strategy);
      print('🔍 [DEBUG] Payoff months resolved: $payoffMonths');

      print('🔍 [DEBUG] Generating metrics');
      // Fetch interest savings (dollars + months sooner)
      final savings = await financialDataService.getInterestSavingsVsMinimum();
      final metrics = await _generateMetrics(
        goal,
        strategy,
        userData,
        payoffMonths,
        extra: {'interestSavingsDollars': savings.dollars, 'interestSavingsMonths': savings.months},
      );
      print('🔍 [DEBUG] Generated metrics: ${metrics.keys}');

      print('🔍 [DEBUG] Creating FinancialAnalysis object');
      final analysis = FinancialAnalysis(
        goal: goal,
        strategy: strategy,
        userData: userData,
        insights: insights,
        recommendations: recommendations,
        metrics: metrics,
        generatedAt: DateTime.now(),
      );
      
      print('🔍 [DEBUG] FinancialAnalysis created successfully');
      return analysis;
    } catch (e, stackTrace) {
      print('❌ [ERROR] MockAnalysisService.generateAnalysis failed: $e');
      print('❌ [ERROR] Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Merge real user data with mock fallbacks for missing values
  Map<String, dynamic> _mergeRealDataWithMockFallbacks(Map<String, dynamic> realData) {
    print('🔍 [DEBUG] Merging real data with mock fallbacks');
    
    // Use real total debt if available, otherwise use mock value
    final totalDebt = (realData['totalDebt'] as num?)?.toDouble() ?? 15420.50;
    print('🔍 [DEBUG] Total debt: \$${totalDebt.toStringAsFixed(2)} (real: ${realData['totalDebt'] != null})');
    
    // Use real credit cards if available, otherwise use mock data
    final creditCards = realData['creditCards'] as List<Map<String, dynamic>>? ?? _getMockCreditCards();
    print('🔍 [DEBUG] Credit cards: ${creditCards.length} (real: ${(realData['creditCards'] as List?)?.isNotEmpty == true})');
    
    // Use real loans if available, otherwise use mock data
    final loans = realData['loans'] as List<Map<String, dynamic>>? ?? _getMockLoans();
    print('🔍 [DEBUG] Loans: ${loans.length} (real: ${(realData['loans'] as List?)?.isNotEmpty == true})');
    
    // Use real bank accounts if available, otherwise use mock data
    final bankAccounts = realData['bankAccounts'] as List<Map<String, dynamic>>? ?? _getMockBankAccounts();
    print('🔍 [DEBUG] Bank accounts: ${bankAccounts.length} (real: ${(realData['bankAccounts'] as List?)?.isNotEmpty == true})');
    
    // Use real monthly expenses if available, otherwise use mock value
    final monthlyExpenses = (realData['monthlyExpenses'] as num?)?.toDouble() ?? 201.89;
    final expensesSource = realData['expensesSource'] as String? ?? 'mock';
    print('🔍 [DEBUG] Monthly expenses (debt payments): \$${monthlyExpenses.toStringAsFixed(2)} (source: $expensesSource)');
    
    // Track monthly income for debt-to-income ratio calculation
    final monthlyIncome = (realData['monthlyIncome'] as num?)?.toDouble();
    print('🔍 [DEBUG] Monthly income: ${monthlyIncome != null ? '\$${monthlyIncome.toStringAsFixed(2)}' : 'NULL (will show Add Income to Calculate)'}');
    
    return {
      'totalDebt': totalDebt,
      'creditCards': creditCards,
      'loans': loans,
      'bankAccounts': bankAccounts,
      'monthlyIncome': monthlyIncome, // Keep null if not available
      'monthlyExpenses': monthlyExpenses,
      'creditScore': (realData['creditScore'] as num?)?.toInt() ?? 720,
      'expensesSource': expensesSource,
    };
  }

  List<Map<String, dynamic>> _getMockCreditCards() {
    return [
      {'name': 'Credit Card 1', 'balance': 3240.75, 'apr': 18.99, 'limit': 8000.0},
      {'name': 'Credit Card 2', 'balance': 1890.25, 'apr': 15.99, 'limit': 15000.0},
      {'name': 'Credit Card 3', 'balance': 2890.50, 'apr': 16.99, 'limit': 12000.0},
    ];
  }

  List<Map<String, dynamic>> _getMockLoans() {
    return [
      {'name': 'Student Loan', 'balance': 7420.00, 'apr': 5.50, 'monthly': 180.0},
      {'name': 'Car Loan', 'balance': 0.00, 'apr': 0.00, 'monthly': 0.0},
    ];
  }

  List<Map<String, dynamic>> _getMockBankAccounts() {
    return [
      {'name': 'Checking Account', 'balance': 2840.75, 'type': 'checking'},
      {'name': 'Savings Account', 'balance': 12560.00, 'type': 'savings'},
    ];
  }



  List<AnalysisInsight> _generateInsights(String goal, String strategy, Map<String, dynamic> userData) {
    final insights = <AnalysisInsight>[];

    switch (goal) {
      case 'Pay off debt':
        if (strategy.contains('Avalanche')) {
          insights.addAll([
            AnalysisInsight(
              title: 'High-Interest Debt Focus',
              description: 'Focus on paying off your highest interest rate debt first to minimize total interest paid over time.',
              type: InsightType.opportunity,
              impactScore: 85.0,
            ),
            AnalysisInsight(
              title: 'Debt Management Strategy',
              description: 'The avalanche method can save you hundreds of dollars in interest compared to minimum payments.',
              type: InsightType.positive,
              impactScore: 70.0,
            ),
          ]);
        } else if (strategy.contains('Snowball')) {
          insights.addAll([
            AnalysisInsight(
              title: 'Quick Wins Available',
              description: 'Start with your smallest debt balance to build momentum and confidence in your debt payoff journey.',
              type: InsightType.opportunity,
              impactScore: 75.0,
            ),
            AnalysisInsight(
              title: 'Psychological Benefits',
              description: 'The snowball method provides emotional wins that help maintain motivation throughout your debt payoff journey.',
              type: InsightType.positive,
              impactScore: 90.0,
            ),
          ]);
        }
        break;

      case 'Build emergency fund':
        insights.addAll([
          AnalysisInsight(
            title: 'Emergency Fund Importance',
            description: 'An emergency fund protects you from unexpected expenses and provides financial peace of mind.',
            type: InsightType.positive,
            impactScore: 85.0,
          ),
          AnalysisInsight(
            title: 'Savings Strategy',
            description: 'Consistent monthly contributions to your emergency fund will help you reach your goal faster.',
            type: InsightType.opportunity,
            impactScore: 90.0,
          ),
        ]);
        break;

      case 'Optimize budget':
        insights.addAll([
          AnalysisInsight(
            title: 'Budget Planning Benefits',
            description: 'A well-structured budget helps you track spending and identify areas for improvement.',
            type: InsightType.positive,
            impactScore: 80.0,
          ),
          AnalysisInsight(
            title: 'Optimization Opportunities',
            description: 'Regular budget reviews can help you find extra money for savings and debt payoff.',
            type: InsightType.opportunity,
            impactScore: 75.0,
          ),
        ]);
        break;
      case 'Improve credit':
        if (strategy.contains('Dispute errors')) {
          insights.addAll([
            AnalysisInsight(
              title: 'Credit Report Accuracy',
              description: 'Disputing errors on your credit report can quickly improve your score by removing inaccurate negative information.',
              type: InsightType.opportunity,
              impactScore: 85.0,
            ),
            AnalysisInsight(
              title: 'Documentation Process',
              description: 'Keep detailed records of all disputes and follow up regularly to ensure errors are corrected.',
              type: InsightType.positive,
              impactScore: 70.0,
            ),
          ]);
        } else if (strategy.contains('Reduce utilization')) {
          insights.addAll([
            AnalysisInsight(
              title: 'Utilization Impact',
              description: 'Credit utilization below 30% significantly improves your score, with under 10% being optimal.',
              type: InsightType.opportunity,
              impactScore: 90.0,
            ),
            AnalysisInsight(
              title: 'Payment Timing',
              description: 'Making payments before statement dates helps maintain lower reported utilization ratios.',
              type: InsightType.positive,
              impactScore: 75.0,
            ),
          ]);
        } else if (strategy.contains('On-time automation')) {
          insights.addAll([
            AnalysisInsight(
              title: 'Payment History Priority',
              description: 'Payment history accounts for 35% of your credit score, making automation essential for improvement.',
              type: InsightType.opportunity,
              impactScore: 95.0,
            ),
            AnalysisInsight(
              title: 'Consistency Benefits',
              description: 'Automated payments ensure you never miss a due date and build positive payment history.',
              type: InsightType.positive,
              impactScore: 85.0,
            ),
          ]);
        } else {
          insights.addAll([
            AnalysisInsight(
              title: 'Credit Building Strategy',
              description: 'Focus on payment history, utilization ratios, and account age to improve your credit score.',
              type: InsightType.opportunity,
              impactScore: 80.0,
            ),
            AnalysisInsight(
              title: 'Timeline Expectations',
              description: 'Credit improvements typically show results within 3-6 months of consistent positive habits.',
              type: InsightType.positive,
              impactScore: 70.0,
            ),
          ]);
        }
        break;
      case 'Plan investments':
        insights.addAll([
          AnalysisInsight(
            title: 'Investment Foundation',
            description: 'A solid emergency fund and manageable debt create the foundation for successful investing.',
            type: InsightType.opportunity,
            impactScore: 85.0,
          ),
          AnalysisInsight(
            title: 'Long-term Growth',
            description: 'Time in the market beats timing the market - consistent investing builds wealth over time.',
            type: InsightType.positive,
            impactScore: 80.0,
          ),
        ]);
        break;
      case 'Understand cash flow':
        insights.addAll([
          AnalysisInsight(
            title: 'Cash Flow Visibility',
            description: 'Understanding when money comes in and goes out helps you plan and avoid financial stress.',
            type: InsightType.opportunity,
            impactScore: 75.0,
          ),
          AnalysisInsight(
            title: 'Predictable Patterns',
            description: 'Identifying recurring patterns helps you prepare for seasonal changes and plan ahead.',
            type: InsightType.positive,
            impactScore: 70.0,
          ),
        ]);
        break;
    }

    return insights;
  }

  List<Recommendation> _generateRecommendations(String goal, String strategy, Map<String, dynamic> userData) {
    final recommendations = <Recommendation>[];

    switch (goal) {
      case 'Pay off debt':
        if (strategy.contains('Avalanche')) {
          recommendations.addAll([
            Recommendation(
              title: 'Focus on Highest Interest Debt',
              description: 'Pay extra towards your highest interest rate debt while making minimum payments on others.',
              action: 'Allocate extra funds to highest APR debt',
              priority: Priority.high,
              estimatedSavings: 500.0,
              timeframeDays: 180,
            ),
            Recommendation(
              title: 'Set Up Automatic Payments',
              description: 'Automate minimum payments on all debts to avoid late fees and credit score damage.',
              action: 'Enable autopay on all accounts',
              priority: Priority.high,
              estimatedSavings: 0.0,
              timeframeDays: 1,
            ),
          ]);
        } else if (strategy.contains('Snowball')) {
          recommendations.addAll([
            Recommendation(
              title: 'Start with Smallest Balance',
              description: 'Focus extra payments on your smallest debt balance to build momentum and confidence.',
              action: 'Pay extra monthly to smallest debt',
              priority: Priority.high,
              estimatedSavings: 200.0,
              timeframeDays: 120,
            ),
            Recommendation(
              title: 'Roll Payments Forward',
              description: 'Once a debt is paid off, apply those payments to your next smallest balance.',
              action: 'Plan payment rollover strategy',
              priority: Priority.medium,
              estimatedSavings: 0.0,
              timeframeDays: 0,
            ),
          ]);
        }
        break;

      case 'Build emergency fund':
        recommendations.addAll([
          Recommendation(
            title: 'Automate Monthly Contributions',
            description: 'Set up automatic transfers to your emergency fund to ensure consistent progress.',
            action: 'Set up auto-transfer to savings',
            priority: Priority.high,
            estimatedSavings: 0.0,
            timeframeDays: 1,
          ),
          Recommendation(
            title: 'Optimize Savings Account',
            description: 'Consider a high-yield savings account to maximize interest earnings on your emergency fund.',
            action: 'Research high-yield savings options',
            priority: Priority.medium,
            estimatedSavings: 300.0,
            timeframeDays: 30,
          ),
        ]);
        break;

      case 'Optimize budget':
        recommendations.addAll([
          Recommendation(
            title: 'Implement 50/30/20 Budget',
            description: 'Allocate 50% to needs, 30% to wants, and 20% to savings and debt payoff.',
            action: 'Set up budget categories',
            priority: Priority.high,
            estimatedSavings: 0.0,
            timeframeDays: 7,
          ),
          Recommendation(
            title: 'Review Monthly Subscriptions',
            description: 'Audit monthly subscriptions and cancel unused services to free up extra money.',
            action: 'Review and cancel unused subscriptions',
            priority: Priority.medium,
            estimatedSavings: 150.0,
            timeframeDays: 14,
          ),
        ]);
        break;
      case 'Improve credit':
        if (strategy.contains('Dispute errors')) {
          recommendations.addAll([
            Recommendation(
              title: 'File Credit Report Disputes',
              description: 'Request free credit reports and dispute any errors you find with all three bureaus.',
              action: 'Download reports from annualcreditreport.com',
              priority: Priority.high,
              estimatedSavings: 0.0,
              timeframeDays: 7,
            ),
            Recommendation(
              title: 'Track Dispute Progress',
              description: 'Follow up on disputes within 30 days and maintain documentation of all correspondence.',
              action: 'Set calendar reminders for dispute follow-ups',
              priority: Priority.high,
              estimatedSavings: 0.0,
              timeframeDays: 30,
            ),
          ]);
        } else if (strategy.contains('Reduce utilization')) {
          recommendations.addAll([
            Recommendation(
              title: 'Lower Credit Card Balances',
              description: 'Pay down credit card balances to below 30% of your limits, aiming for under 10%.',
              action: 'Pay extra toward highest utilization cards',
              priority: Priority.high,
              estimatedSavings: 0.0,
              timeframeDays: 60,
            ),
            Recommendation(
              title: 'Strategic Payment Timing',
              description: 'Make payments before statement closing dates to report lower balances.',
              action: 'Schedule payments 3-5 days before statement dates',
              priority: Priority.medium,
              estimatedSavings: 0.0,
              timeframeDays: 14,
            ),
          ]);
        } else if (strategy.contains('On-time automation')) {
          recommendations.addAll([
            Recommendation(
              title: 'Set Up Automatic Payments',
              description: 'Enable autopay for at least minimum payments on all credit accounts.',
              action: 'Configure autopay on all credit accounts',
              priority: Priority.high,
              estimatedSavings: 0.0,
              timeframeDays: 3,
            ),
            Recommendation(
              title: 'Payment Alerts',
              description: 'Set up account alerts to monitor payment confirmations and account activity.',
              action: 'Enable payment and balance alerts',
              priority: Priority.medium,
              estimatedSavings: 0.0,
              timeframeDays: 7,
            ),
          ]);
        } else {
          recommendations.addAll([
            Recommendation(
              title: 'Monitor Credit Score',
              description: 'Check your credit score monthly to track progress and identify changes.',
              action: 'Sign up for free credit monitoring',
              priority: Priority.medium,
              estimatedSavings: 0.0,
              timeframeDays: 7,
            ),
            Recommendation(
              title: 'Keep Accounts Open',
              description: 'Avoid closing old credit cards as this can hurt your credit history length.',
              action: 'Review account closure decisions carefully',
              priority: Priority.low,
              estimatedSavings: 0.0,
              timeframeDays: 0,
            ),
          ]);
        }
        break;
      case 'Plan investments':
        recommendations.addAll([
          Recommendation(
            title: 'Build Emergency Fund First',
            description: 'Ensure you have 3-6 months of expenses saved before investing significant amounts.',
            action: 'Complete emergency fund before investing',
            priority: Priority.high,
            estimatedSavings: 0.0,
            timeframeDays: 180,
          ),
          Recommendation(
            title: 'Start with Index Funds',
            description: 'Begin with low-cost, diversified index funds for broad market exposure.',
            action: 'Research and invest in broad market index funds',
            priority: Priority.medium,
            estimatedSavings: 0.0,
            timeframeDays: 30,
          ),
        ]);
        break;
      case 'Understand cash flow':
        recommendations.addAll([
          Recommendation(
            title: 'Track Income and Expenses',
            description: 'Monitor all money coming in and going out for at least one full month.',
            action: 'Use app or spreadsheet to track cash flow',
            priority: Priority.high,
            estimatedSavings: 0.0,
            timeframeDays: 30,
          ),
          Recommendation(
            title: 'Create Cash Flow Calendar',
            description: 'Map out when bills are due and when income arrives to optimize timing.',
            action: 'Build monthly cash flow calendar',
            priority: Priority.medium,
            estimatedSavings: 0.0,
            timeframeDays: 14,
          ),
        ]);
        break;
    }

    return recommendations;
  }

  Future<Map<String, dynamic>> _generateMetrics(String goal, String strategy, Map<String, dynamic> userData, int payoffMonths, {Map<String, dynamic>? extra}) async {
    final totalDebt = (userData['totalDebt'] as num?)?.toDouble() ?? 0.0;
    final monthlyIncome = (userData['monthlyIncome'] as num?)?.toDouble(); // Allow null
    final monthlyExpenses = (userData['monthlyExpenses'] as num?)?.toDouble() ?? 201.89;
    
    print('🔍 [DEBUG] _generateMetrics - Monthly income: ${monthlyIncome != null ? '\$${monthlyIncome.toStringAsFixed(2)}' : 'NULL'}');
    print('🔍 [DEBUG] _generateMetrics - Total debt: \$${totalDebt.toStringAsFixed(2)}');
    
    // Calculate debt-to-income ratio only if income is available
    final debtToIncomeRatio = (monthlyIncome != null && monthlyIncome > 0) 
        ? (totalDebt / (monthlyIncome * 12)) * 100 
        : null;
    
    print('🔍 [DEBUG] _generateMetrics - Debt-to-income ratio: ${debtToIncomeRatio != null ? '${debtToIncomeRatio.toStringAsFixed(1)}%' : 'NULL (will show Add Income to Calculate)'}');
    
    // Calculate savings from bank accounts
    final bankAccounts = userData['bankAccounts'] as List<Map<String, dynamic>>? ?? [];
    final currentSavings = bankAccounts.fold<double>(0.0, (sum, account) {
      final balance = (account['balance'] as num?)?.toDouble() ?? 0.0;
      return sum + (balance > 0 ? balance : 0.0); // Only count positive balances
    });
    
    switch (goal) {
      case 'Pay off debt':
        // Compute recommended payment (Hybrid)
        double recommendedPayment = 650.0;
        try {
          final financialDataService = FinancialDataService();
          recommendedPayment = await financialDataService.getRecommendedMonthlyPayment(strategy);
        } catch (_) {}

        final metrics = <String, dynamic>{
          'totalDebt': totalDebt,
          'monthlyExpenses': monthlyExpenses,
          'estimatedPayoffTime': payoffMonths,
          'monthlyPaymentNeeded': recommendedPayment,
          'totalInterestSavings': (extra?['interestSavingsDollars'] as double?) ?? 0.0,
          'interestSavingsMonths': (extra?['interestSavingsMonths'] as int?) ?? 0,
          'debtToIncomeRatio': debtToIncomeRatio,
        };
        return metrics;

      case 'Build emergency fund':
        final targetAmount = monthlyExpenses * 6; // 6 months of expenses
        final progress = targetAmount > 0 ? (currentSavings / targetAmount) * 100 : 0.0;
        final surplus = (monthlyIncome ?? 5200.0) - monthlyExpenses; // Use fallback for surplus calculation
        final monthsToTarget = surplus > 0 && progress < 100 ? ((targetAmount - currentSavings) / surplus).ceil() : 0;
        
        return {
          'currentSavings': currentSavings,
          'monthlyExpenses': monthlyExpenses,
          'targetAmount': targetAmount,
          'progress': progress.clamp(0.0, 100.0),
          'monthsToTarget': monthsToTarget,
          'monthlyContribution': surplus * 0.6, // Suggest 60% of surplus for emergency fund
        };

      case 'Optimize budget':
        final incomeForCalc = monthlyIncome ?? 5200.0; // Use fallback for budget calculations
        final surplus = incomeForCalc - monthlyExpenses;
        final savingsRate = incomeForCalc > 0 ? (surplus / incomeForCalc) * 100 : 0.0;
        
        return {
          'monthlyIncome': incomeForCalc,
          'monthlyExpenses': monthlyExpenses,
          'surplus': surplus,
          'savingsRate': savingsRate,
          'potentialSavings': 1800.0, // Keep as estimate for now
        };

      case 'Improve credit':
        // For credit improvement, show utilization and payment metrics
        final creditCards = userData['creditCards'] as List<Map<String, dynamic>>? ?? [];
        double totalBalance = 0.0;
        double totalLimit = 0.0;
        
        for (final card in creditCards) {
          totalBalance += (card['balance'] as num?)?.toDouble() ?? 0.0;
          totalLimit += (card['limit'] as num?)?.toDouble() ?? 0.0;
        }
        
        final utilizationRate = totalLimit > 0 ? (totalBalance / totalLimit) * 100 : 0.0;
        final targetUtilization = 30.0; // Target under 30%
        final amountToPayDown = totalLimit > 0 ? ((utilizationRate - targetUtilization) / 100 * totalLimit).clamp(0.0, totalBalance) : 0.0;
        
        return {
          'currentUtilization': utilizationRate,
          'targetUtilization': targetUtilization,
          'totalBalance': totalBalance,
          'totalLimit': totalLimit,
          'amountToPayDown': amountToPayDown,
          'estimatedScoreImprovement': amountToPayDown > 0 ? 25.0 : 10.0, // Estimated points improvement
        };

      case 'Plan investments':
        final incomeForCalc = monthlyIncome ?? 5200.0;
        final emergencyFundTarget = monthlyExpenses * 6;
        final currentSavings = (userData['bankAccounts'] as List<Map<String, dynamic>>?)
            ?.fold(0.0, (sum, account) => sum + ((account['balance'] as num?)?.toDouble() ?? 0.0)) ?? 0.0;
        final hasEmergencyFund = currentSavings >= emergencyFundTarget;
        final surplus = incomeForCalc - monthlyExpenses;
        final recommendedInvestment = hasEmergencyFund ? surplus * 0.8 : 0.0; // 80% of surplus if emergency fund is complete
        
        return {
          'monthlyIncome': incomeForCalc,
          'monthlyExpenses': monthlyExpenses,
          'emergencyFundStatus': hasEmergencyFund ? 'Complete' : 'In Progress',
          'currentSavings': currentSavings,
          'emergencyFundTarget': emergencyFundTarget,
          'recommendedMonthlyInvestment': recommendedInvestment,
          'projectedAnnualReturn': recommendedInvestment * 12 * 0.07, // Assume 7% annual return
        };

      case 'Understand cash flow':
        final incomeForCalc = monthlyIncome ?? 5200.0;
        final surplus = incomeForCalc - monthlyExpenses;
        final cashFlowRatio = incomeForCalc > 0 ? (surplus / incomeForCalc) * 100 : 0.0;
        final minimumCashFlow = monthlyExpenses * 0.1; // 10% of expenses as minimum cash buffer
        
        return {
          'monthlyIncome': incomeForCalc,
          'monthlyExpenses': monthlyExpenses,
          'netCashFlow': surplus,
          'cashFlowRatio': cashFlowRatio,
          'minimumBuffer': minimumCashFlow,
          'bufferStatus': surplus >= minimumCashFlow ? 'Healthy' : 'Low',
          'daysOfExpensesCovered': surplus > 0 ? (surplus / (monthlyExpenses / 30)) : 0.0,
        };

      default:
        // Fallback metrics for any unhandled cases
        final incomeForCalc = monthlyIncome ?? 5200.0;
        return {
          'monthlyIncome': incomeForCalc,
          'monthlyExpenses': monthlyExpenses,
          'netCashFlow': incomeForCalc - monthlyExpenses,
          'goal': goal,
          'strategy': strategy,
        };
    }
  }
}
