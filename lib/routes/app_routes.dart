import 'package:flutter/material.dart';
import '../presentation/dashboard/dashboard.dart';
import '../presentation/settings/settings.dart';
import '../presentation/financial_reports/financial_reports.dart';
import '../presentation/account_management/account_management.dart';
import '../presentation/rewards/rewards.dart';
import '../presentation/firebase_test/firebase_test_screen.dart';
//import '../presentation/add_transaction/add_transaction.dart';

class AppRoutes {
  // TODO: Add your routes here
  static const String initial = '/';
  static const String dashboard = '/dashboard';
  static const String settings = '/settings';
  static const String financialReports = '/financial-reports';
  static const String accountManagement = '/account-management';
  static const String rewards = '/rewards';
  static const String firebaseTest = '/firebase-test';
  //static const String addTransaction = '/add-transaction';

  static Map<String, WidgetBuilder> routes = {
    initial: (context) => Dashboard(),
    dashboard: (context) => Dashboard(),
    settings: (context) => Settings(),
    financialReports: (context) => FinancialReports(),
    accountManagement: (context) => AccountManagement(),
    rewards: (context) => Rewards(),
    firebaseTest: (context) => FirebaseTestScreen(),
    //addTransaction: (context) => AddTransaction(),
    // TODO: Add your other routes here
  };
}
