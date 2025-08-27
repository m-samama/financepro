import '../../core/models/financial_analysis.dart';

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

      // Mock user data (in real implementation, this would come from user's accounts)
      print('🔍 [DEBUG] Generating mock user data');
      final userData = _generateMockUserData();
      print('🔍 [DEBUG] Mock user data generated: ${userData.keys}');
      
      // Generate analysis based on goal and strategy
      print('🔍 [DEBUG] Generating insights');
      final insights = _generateInsights(goal, strategy, userData);
      print('🔍 [DEBUG] Generated ${insights.length} insights');
      
      print('🔍 [DEBUG] Generating recommendations');
      final recommendations = _generateRecommendations(goal, strategy, userData);
      print('🔍 [DEBUG] Generated ${recommendations.length} recommendations');
      
      print('🔍 [DEBUG] Generating metrics');
      final metrics = _generateMetrics(goal, strategy, userData);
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

  Map<String, dynamic> _generateMockUserData() {
    return {
      'totalDebt': 15420.50,
      'creditCards': [
        {'name': 'Credit Card 1', 'balance': 3240.75, 'apr': 18.99, 'limit': 8000.0},
        {'name': 'Credit Card 2', 'balance': 1890.25, 'apr': 15.99, 'limit': 15000.0},
        {'name': 'Credit Card 3', 'balance': 2890.50, 'apr': 16.99, 'limit': 12000.0},
      ],
      'loans': [
        {'name': 'Student Loan', 'balance': 7420.00, 'apr': 5.50, 'monthly': 180.0},
        {'name': 'Car Loan', 'balance': 0.00, 'apr': 0.00, 'monthly': 0.0},
      ],
      'bankAccounts': [
        {'name': 'Checking Account', 'balance': 2840.75, 'type': 'checking'},
        {'name': 'Savings Account', 'balance': 12560.00, 'type': 'savings'},
      ],
      'monthlyIncome': 5200.00,
      'monthlyExpenses': 3800.00,
      'creditScore': 720,
    };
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
    }

    return recommendations;
  }

  Map<String, dynamic> _generateMetrics(String goal, String strategy, Map<String, dynamic> userData) {
    switch (goal) {
      case 'Pay off debt':
        return {
          'totalDebt': 15420.0,
          'debtToIncomeRatio': 24.6,
          'estimatedPayoffTime': strategy.contains('Avalanche') ? 18 : 22,
          'totalInterestSavings': strategy.contains('Avalanche') ? 2840.0 : 2150.0,
          'monthlyPaymentNeeded': 650.0,
        };

      case 'Build emergency fund':
        return {
          'currentSavings': 12560.0,
          'targetAmount': 22800.0,
          'progress': 55.1,
          'monthsToTarget': 8,
          'monthlyContribution': 800.0,
        };

      case 'Optimize budget':
        return {
          'monthlyIncome': 5200.0,
          'monthlyExpenses': 3800.0,
          'surplus': 1400.0,
          'savingsRate': 26.9,
          'potentialSavings': 1800.0,
        };

      default:
        return {};
    }
  }
}
