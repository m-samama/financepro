class FinancialAnalysis {
  final String goal;
  final String strategy;
  final Map<String, dynamic> userData;
  final List<AnalysisInsight> insights;
  final List<Recommendation> recommendations;
  final Map<String, dynamic> metrics;
  final DateTime generatedAt;

  FinancialAnalysis({
    required this.goal,
    required this.strategy,
    required this.userData,
    required this.insights,
    required this.recommendations,
    required this.metrics,
    required this.generatedAt,
  });
}

class AnalysisInsight {
  final String title;
  final String description;
  final InsightType type;
  final double? impactScore; // 0-100

  AnalysisInsight({
    required this.title,
    required this.description,
    required this.type,
    this.impactScore,
  });
}

class Recommendation {
  final String title;
  final String description;
  final String action;
  final Priority priority;
  final double? estimatedSavings;
  final int? timeframeDays;

  Recommendation({
    required this.title,
    required this.description,
    required this.action,
    required this.priority,
    this.estimatedSavings,
    this.timeframeDays,
  });
}

enum InsightType {
  positive,
  warning,
  opportunity,
  risk,
}

enum Priority {
  high,
  medium,
  low,
}
