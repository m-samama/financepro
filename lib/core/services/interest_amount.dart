/// Centralized interest calculations used across the app.
///
/// All methods are pure functions and do not mutate input data.
class InterestAmount {
  /// Calculate monthly interest for a revolving balance (e.g., credit card).
  ///
  /// - [balance]: current principal balance
  /// - [annualPercentageRate]: APR as a percentage (e.g., 18.99)
  /// Returns the interest portion for one month (simple APR/12 method).
  static double creditCardMonthlyInterest({
    required double balance,
    required double annualPercentageRate,
  }) {
    if (balance <= 0 || annualPercentageRate <= 0) return 0.0;
    return balance * (annualPercentageRate / 100.0) / 12.0;
  }

  /// Calculate monthly interest for a loan (simple APR/12 model).
  ///
  /// If you later adopt amortization schedules, swap the implementation here
  /// to keep callers unchanged.
  static double loanMonthlyInterest({
    required double balance,
    required double annualPercentageRate,
  }) {
    if (balance <= 0 || annualPercentageRate <= 0) return 0.0;
    return balance * (annualPercentageRate / 100.0) / 12.0;
  }

  /// Calculate a typical minimum payment for a credit card.
  ///
  /// Current formula mirrors the UI logic:
  ///   minimum = (balance * 2%) + monthlyInterest, with a $25 floor.
  static double creditCardMinimumPayment({
    required double balance,
    required double annualPercentageRate,
  }) {
    final monthlyInterest = creditCardMonthlyInterest(
      balance: balance,
      annualPercentageRate: annualPercentageRate,
    );
    double minPayment = (balance * 0.02) + monthlyInterest;
    if (minPayment < 25.0) minPayment = 25.0;
    return minPayment;
  }

  /// Derive monthly interest for an account map using standard field names.
  ///
  /// Expects fields:
  /// - type: 'Credit Card' | 'Loan' | 'Bank Account'
  /// - currentBalance: number or string
  /// - interestRate: number or string (APR %)
  static double monthlyInterestFromAccount(Map<String, dynamic> account) {
    final type = (account['type'] as String?)?.toLowerCase().trim();
    final balance = _toDouble(account['currentBalance']);
    final apr = _toDouble(account['interestRate']);

    if (type == 'credit card') {
      return creditCardMonthlyInterest(balance: balance, annualPercentageRate: apr);
    }
    if (type == 'loan') {
      return loanMonthlyInterest(balance: balance, annualPercentageRate: apr);
    }
    return 0.0;
  }

  /// Sum monthly interest across multiple accounts.
  static double totalMonthlyInterest(Iterable<Map<String, dynamic>> accounts) {
    double total = 0.0;
    for (final acc in accounts) {
      total += monthlyInterestFromAccount(acc);
    }
    return total;
  }

  // ----- helpers -----

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) {
      final v = double.tryParse(value);
      if (v != null) return v;
    }
    return 0.0;
  }
}


