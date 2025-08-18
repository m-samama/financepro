import 'dart:math';

class DebtRepaymentCalculator {
  /// Calculate repayment timeline for different strategies
  static Map<String, List<RepaymentPoint>> calculateRepaymentStrategies({
    required double currentBalance,
    required double annualInterestRate,
    required double minimumPayment,
    double? fixedPaymentAmount,
  }) {
    final monthlyInterestRate = annualInterestRate / 12 / 100;
    
    return {
      'Minimum Payment': _calculateMinimumPaymentStrategy(
        currentBalance,
        monthlyInterestRate,
        minimumPayment,
      ),
      'Fixed Amount': _calculateFixedAmountStrategy(
        currentBalance,
        monthlyInterestRate,
        fixedPaymentAmount ?? (minimumPayment * 1.5),
      ),
      'Avalanche Method': _calculateAvalancheStrategy(
        currentBalance,
        monthlyInterestRate,
        minimumPayment,
      ),
      'Snowball Method': _calculateSnowballStrategy(
        currentBalance,
        monthlyInterestRate,
        minimumPayment,
      ),
    };
  }

  /// Aggregate multiple credit cards into combined debt data
  static Map<String, dynamic> aggregateCreditCards(List<Map<String, dynamic>> creditCards) {
    if (creditCards.isEmpty) {
      return {
        'totalBalance': 0.0,
        'weightedInterestRate': 0.0,
        'totalMinimumPayment': 0.0,
        'cardCount': 0,
        'accountName': 'No Credit Cards',
      };
    }

    double totalBalance = 0.0;
    double totalInterestWeighted = 0.0;
    double totalMinimumPayment = 0.0;
    List<String> cardNames = [];

    for (Map<String, dynamic> card in creditCards) {
      double balance = (card['currentBalance'] as num).toDouble();
      double interestRate = (card['interestRate'] as num?)?.toDouble() ?? 18.99;
      double minimumPayment = (card['minimumPayment'] as num?)?.toDouble() ?? 25.0;
      String cardName = card['accountName'] as String? ?? 'Unknown Card';

      totalBalance += balance;
      totalInterestWeighted += balance * interestRate;
      totalMinimumPayment += minimumPayment;
      cardNames.add(cardName);
    }

    // Calculate weighted average interest rate
    double weightedInterestRate = totalBalance > 0 ? totalInterestWeighted / totalBalance : 0.0;

    return {
      'totalBalance': totalBalance,
      'weightedInterestRate': weightedInterestRate,
      'totalMinimumPayment': totalMinimumPayment,
      'cardCount': creditCards.length,
      'accountName': creditCards.length == 1 
          ? creditCards.first['accountName'] 
          : '${creditCards.length} Credit Cards',
      'cardNames': cardNames,
    };
  }

  /// Calculate combined repayment strategies for multiple credit cards
  static Map<String, List<RepaymentPoint>> calculateCombinedRepaymentStrategies({
    required List<Map<String, dynamic>> creditCards,
    double? fixedPaymentAmount,
  }) {
    if (creditCards.isEmpty) {
      return {};
    }

    Map<String, dynamic> aggregatedData = aggregateCreditCards(creditCards);
    
    return calculateRepaymentStrategies(
      currentBalance: aggregatedData['totalBalance'],
      annualInterestRate: aggregatedData['weightedInterestRate'],
      minimumPayment: aggregatedData['totalMinimumPayment'],
      fixedPaymentAmount: fixedPaymentAmount,
    );
  }

  /// Calculate minimum payment strategy (slowest repayment)
  static List<RepaymentPoint> _calculateMinimumPaymentStrategy(
    double balance,
    double monthlyInterestRate,
    double minimumPayment,
  ) {
    List<RepaymentPoint> points = [];
    double remainingBalance = balance;
    int month = 0;
    const int maxMonths = 1200; // 100 years max to prevent infinite loops
    
    points.add(RepaymentPoint(month, remainingBalance));
    
    while (remainingBalance > 0 && month < maxMonths) {
      double interest = remainingBalance * monthlyInterestRate;
      double principalPayment = minimumPayment - interest;
      
      if (principalPayment <= 0) {
        // Payment only covers interest, add one more point and break
        points.add(RepaymentPoint(month + 1, remainingBalance));
        break;
      }
      
      remainingBalance = max(0, remainingBalance - principalPayment);
      month += 6; // Add points every 6 months for performance
      
      // Add point for this month
      points.add(RepaymentPoint(month, remainingBalance));
    }
    
    return points;
  }

  /// Calculate fixed amount strategy
  static List<RepaymentPoint> _calculateFixedAmountStrategy(
    double balance,
    double monthlyInterestRate,
    double fixedPayment,
  ) {
    List<RepaymentPoint> points = [];
    double remainingBalance = balance;
    int month = 0;
    const int maxMonths = 1200; // 100 years max to prevent infinite loops
    
    points.add(RepaymentPoint(month, remainingBalance));
    
    while (remainingBalance > 0 && month < maxMonths) {
      double interest = remainingBalance * monthlyInterestRate;
      double principalPayment = fixedPayment - interest;
      
      if (principalPayment <= 0) {
        // Payment only covers interest, add one more point and break
        points.add(RepaymentPoint(month + 1, remainingBalance));
        break;
      }
      
      remainingBalance = max(0, remainingBalance - principalPayment);
      month += 6; // Add points every 6 months for performance
      
      // Add point for this month
      points.add(RepaymentPoint(month, remainingBalance));
    }
    
    return points;
  }

  /// Calculate avalanche method (pay highest interest first)
  static List<RepaymentPoint> _calculateAvalancheStrategy(
    double balance,
    double monthlyInterestRate,
    double minimumPayment,
  ) {
    List<RepaymentPoint> points = [];
    double remainingBalance = balance;
    int month = 0;
    const int maxMonths = 1200; // 100 years max to prevent infinite loops
    
    // Avalanche method: pay minimum + extra toward highest interest debt
    double extraPayment = minimumPayment * 0.5; // Assume 50% extra payment
    double totalPayment = minimumPayment + extraPayment;
    
    points.add(RepaymentPoint(month, remainingBalance));
    
    while (remainingBalance > 0 && month < maxMonths) {
      double interest = remainingBalance * monthlyInterestRate;
      double principalPayment = totalPayment - interest;
      
      if (principalPayment <= 0) {
        // Payment only covers interest, add one more point and break
        points.add(RepaymentPoint(month + 1, remainingBalance));
        break;
      }
      
      remainingBalance = max(0, remainingBalance - principalPayment);
      month += 6; // Add points every 6 months for performance
      
      // Add point for this month
      points.add(RepaymentPoint(month, remainingBalance));
    }
    
    return points;
  }

  /// Calculate snowball method (pay smallest balance first)
  static List<RepaymentPoint> _calculateSnowballStrategy(
    double balance,
    double monthlyInterestRate,
    double minimumPayment,
  ) {
    List<RepaymentPoint> points = [];
    double remainingBalance = balance;
    int month = 0;
    const int maxMonths = 12000; // 1000 years max to prevent infinite loops
    
    // Snowball method: pay minimum + extra toward smallest debt
    // For single debt, similar to avalanche but with psychological benefits
    double extraPayment = minimumPayment * 0.4; // Assume 40% extra payment
    double totalPayment = minimumPayment + extraPayment;
    
    points.add(RepaymentPoint(month, remainingBalance));
    
    while (remainingBalance > 0 && month < maxMonths) {
      double interest = remainingBalance * monthlyInterestRate;
      double principalPayment = totalPayment - interest;
      
      if (principalPayment <= 0) {
        // Payment only covers interest, add one more point and break
        points.add(RepaymentPoint(month + 1, remainingBalance));
        break;
      }
      
      remainingBalance = max(0, remainingBalance - principalPayment);
      month += 6; // Add points every 6 months for performance
      
      // Add point for this month
      points.add(RepaymentPoint(month, remainingBalance));
    }
    
    return points;
  }
  static double calculateTotalInterest({
    required double currentBalance,
    required double annualInterestRate,
    required double monthlyPayment,
  }) {
    double remainingBalance = currentBalance;
    double totalInterest = 0;
    double monthlyInterestRate = annualInterestRate / 12 / 100;
    
    while (remainingBalance > 0) {
      double interest = remainingBalance * monthlyInterestRate;
      totalInterest += interest;
      
      double principalPayment = monthlyPayment - interest;
      if (principalPayment <= 0) break;
      
      remainingBalance = max(0, remainingBalance - principalPayment);
    }
    
    return totalInterest;
  }

  /// Calculate time to pay off debt
  static int calculateTimeToPayOff({
    required double currentBalance,
    required double annualInterestRate,
    required double monthlyPayment,
  }) {
    double remainingBalance = currentBalance;
    double monthlyInterestRate = annualInterestRate / 12 / 100;
    int months = 0;
    
    while (remainingBalance > 0 && months < 120) {
      double interest = remainingBalance * monthlyInterestRate;
      double principalPayment = monthlyPayment - interest;
      
      if (principalPayment <= 0) break;
      
      remainingBalance = max(0, remainingBalance - principalPayment);
      months++;
    }
    
    return months;
  }

  /// Get recommended payment strategy based on user's financial situation
  static String getRecommendedStrategy({
    required double currentBalance,
    required double annualInterestRate,
    required double monthlyIncome,
    required double monthlyExpenses,
  }) {
    double availableForDebt = monthlyIncome - monthlyExpenses;
    double minimumPayment = currentBalance * (annualInterestRate / 100) / 12;
    
    if (availableForDebt < minimumPayment * 1.5) {
      return 'Minimum Payment';
    } else if (annualInterestRate > 15) {
      return 'Avalanche Method';
    } else {
      return 'Fixed Amount';
    }
  }
}

/// Data class for repayment timeline points
class RepaymentPoint {
  final int month;
  final double balance;
  
  RepaymentPoint(this.month, this.balance);
  
  @override
  String toString() => 'RepaymentPoint(month: $month, balance: \$${balance.toStringAsFixed(2)})';
} 