import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'transaction_service.dart';
import 'account_storage_service.dart';
import 'auth_service.dart';

class FirebaseTestService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  /// Test Firebase connection and authentication
  static Future<Map<String, dynamic>> testFirebaseConnection() async {
    final results = <String, dynamic>{
      'timestamp': DateTime.now().toIso8601String(),
      'tests': {},
    };

    print('🔥 Starting Firebase Test Suite...');

    // Test 1: Firebase Auth
    try {
      final user = _auth.currentUser;
      results['tests']['auth'] = {
        'status': user != null ? 'CONNECTED' : 'NOT_AUTHENTICATED',
        'user_id': user?.uid,
        'email': user?.email,
      };
      print('✅ Auth Status: ${user != null ? "Connected" : "Not authenticated"}');
    } catch (e) {
      results['tests']['auth'] = {'status': 'ERROR', 'error': e.toString()};
      print('❌ Auth Error: $e');
    }

    // Test 2: Firestore Connection
    try {
      await _firestore.collection('test').doc('connection').set({
        'timestamp': FieldValue.serverTimestamp(),
        'test': 'Firebase connection test',
      });
      results['tests']['firestore'] = {'status': 'CONNECTED'};
      print('✅ Firestore: Connected');
    } catch (e) {
      results['tests']['firestore'] = {'status': 'ERROR', 'error': e.toString()};
      print('❌ Firestore Error: $e');
    }

    // Test 3: Analytics
    try {
      await _analytics.logEvent(name: 'firebase_test_executed');
      results['tests']['analytics'] = {'status': 'CONNECTED'};
      print('✅ Analytics: Connected');
    } catch (e) {
      results['tests']['analytics'] = {'status': 'ERROR', 'error': e.toString()};
      print('❌ Analytics Error: $e');
    }

    return results;
  }

  /// Create test user account
  static Future<Map<String, dynamic>> createTestUser() async {
    print('🧪 Creating test user...');
    
    try {
      // Generate test credentials
      final testEmail = 'test_${DateTime.now().millisecondsSinceEpoch}@financetracker.test';
      final testPassword = 'TestPassword123!';
      final testName = 'Test User ${DateTime.now().millisecondsSinceEpoch}';

      // Register test user
      final result = await AuthService.register(testName, testEmail, testPassword);
      
      if (result['success'] as bool) {
        print('✅ Test user created: $testEmail');
        return {
          'status': 'SUCCESS',
          'email': testEmail,
          'password': testPassword,
          'name': testName,
        };
      } else {
        print('❌ Failed to create test user');
        return {'status': 'FAILED', 'error': 'Registration failed'};
      }
    } catch (e) {
      print('❌ Test user creation error: $e');
      return {'status': 'ERROR', 'error': e.toString()};
    }
  }

  /// Send mock transaction data to Firebase
  static Future<List<Map<String, dynamic>>> sendMockTransactions() async {
    print('🧪 Sending mock transactions to Firebase...');
    
    final mockTransactions = [
      {
        'amount': 250.75,
        'category': 'Groceries',
        'account': 'Chase Checking',
        'date': DateTime.now().subtract(Duration(days: 1)).toIso8601String(),
        'description': 'Weekly grocery shopping',
        'merchant': 'Whole Foods Market',
        'type': 'expense',
        'tags': ['food', 'weekly'],
        'recurring': false,
        'receiptImagePath': null,
      },
      {
        'amount': 45.00,
        'category': 'Transportation',
        'account': 'Chase Checking',
        'date': DateTime.now().subtract(Duration(days: 2)).toIso8601String(),
        'description': 'Gas fill-up',
        'merchant': 'Shell Station',
        'type': 'expense',
        'tags': ['gas', 'car'],
        'recurring': false,
        'receiptImagePath': null,
      },
      {
        'amount': 3200.00,
        'category': 'Salary',
        'account': 'Chase Checking',
        'date': DateTime.now().subtract(Duration(days: 3)).toIso8601String(),
        'description': 'Monthly salary deposit',
        'merchant': 'ABC Company Inc',
        'type': 'income',
        'tags': ['salary', 'monthly'],
        'recurring': true,
        'receiptImagePath': null,
      },
      {
        'amount': 89.99,
        'category': 'Entertainment',
        'account': 'Chase Credit Card',
        'date': DateTime.now().subtract(Duration(hours: 5)).toIso8601String(),
        'description': 'Netflix subscription',
        'merchant': 'Netflix',
        'type': 'expense',
        'tags': ['streaming', 'subscription'],
        'recurring': true,
        'receiptImagePath': null,
      },
      {
        'amount': 1250.00,
        'category': 'Housing',
        'account': 'Chase Checking',
        'date': DateTime.now().subtract(Duration(days: 5)).toIso8601String(),
        'description': 'Monthly rent payment',
        'merchant': 'Property Management Co',
        'type': 'expense',
        'tags': ['rent', 'monthly'],
        'recurring': true,
        'receiptImagePath': null,
      },
    ];

    final results = <Map<String, dynamic>>[];

    for (final transaction in mockTransactions) {
      try {
        final success = await TransactionService.saveTransaction(transaction);
        results.add({
          'transaction': transaction,
          'status': success ? 'SUCCESS' : 'FAILED',
          'timestamp': DateTime.now().toIso8601String(),
        });
        
        if (success) {
          print('✅ Transaction saved: ${transaction['description']} - \$${transaction['amount']}');
        } else {
          print('❌ Transaction failed: ${transaction['description']}');
        }
      } catch (e) {
        results.add({
          'transaction': transaction,
          'status': 'ERROR',
          'error': e.toString(),
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('❌ Transaction error: ${transaction['description']} - $e');
      }
    }

    return results;
  }

  /// Send mock account data to Firebase
  static Future<List<Map<String, dynamic>>> sendMockAccounts() async {
    print('🧪 Sending mock accounts to Firebase...');
    
    final mockAccounts = [
      {
        'id': 'chase_checking_${DateTime.now().millisecondsSinceEpoch}',
        'name': 'Chase Total Checking',
        'type': 'Bank Account',
        'bankName': 'Chase Bank',
        'accountNumber': '****1234',
        'routingNumber': '021000021',
        'currentBalance': 5420.75,
        'interestRate': 0.01,
        'minimumBalance': 25.00,
        'isOverdue': false,
        'lastPaymentDate': DateTime.now().subtract(Duration(days: 10)).toIso8601String(),
        'nextPaymentDate': DateTime.now().add(Duration(days: 20)).toIso8601String(),
        'category': 'primary',
      },
      {
        'id': 'chase_credit_${DateTime.now().millisecondsSinceEpoch}',
        'name': 'Chase Freedom Unlimited',
        'type': 'Credit Card',
        'bankName': 'Chase Bank',
        'accountNumber': '****5678',
        'currentBalance': 1250.50,
        'creditLimit': 8000.00,
        'interestRate': 19.99,
        'minimumPayment': 35.00,
        'isOverdue': false,
        'lastPaymentDate': DateTime.now().subtract(Duration(days: 15)).toIso8601String(),
        'nextPaymentDate': DateTime.now().add(Duration(days: 15)).toIso8601String(),
        'category': 'credit',
      },
      {
        'id': 'savings_account_${DateTime.now().millisecondsSinceEpoch}',
        'name': 'High Yield Savings',
        'type': 'Bank Account',
        'bankName': 'Marcus by Goldman Sachs',
        'accountNumber': '****9012',
        'currentBalance': 15750.00,
        'interestRate': 4.25,
        'minimumBalance': 0.00,
        'isOverdue': false,
        'category': 'savings',
      },
      {
        'id': 'auto_loan_${DateTime.now().millisecondsSinceEpoch}',
        'name': 'Auto Loan - Honda Civic',
        'type': 'Loan',
        'bankName': 'Honda Financial Services',
        'accountNumber': '****3456',
        'currentBalance': 18500.00,
        'originalBalance': 25000.00,
        'interestRate': 3.9,
        'minimumPayment': 425.00,
        'isOverdue': false,
        'lastPaymentDate': DateTime.now().subtract(Duration(days: 8)).toIso8601String(),
        'nextPaymentDate': DateTime.now().add(Duration(days: 22)).toIso8601String(),
        'category': 'loan',
      },
    ];

    final results = <Map<String, dynamic>>[];

    for (final account in mockAccounts) {
      try {
        await AccountStorageService.saveAccount(account);
        results.add({
          'account': account,
          'status': 'SUCCESS',
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('✅ Account saved: ${account['name']} - \$${account['currentBalance']}');
      } catch (e) {
        results.add({
          'account': account,
          'status': 'ERROR',
          'error': e.toString(),
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('❌ Account error: ${account['name']} - $e');
      }
    }

    return results;
  }

  /// Send analytics events
  static Future<Map<String, dynamic>> sendMockAnalytics() async {
    print('🧪 Sending mock analytics events...');
    
    try {
      // Send various analytics events
      await _analytics.logEvent(
        name: 'user_engagement',
        parameters: {
          'session_duration': 1200,
          'screen_views': 15,
          'transactions_added': 5,
          'accounts_connected': 4,
        },
      );

      await _analytics.logEvent(
        name: 'transaction_analysis',
        parameters: {
          'total_expenses': 1635.74,
          'total_income': 3200.00,
          'top_category': 'housing',
          'spending_trend': 'increasing',
        },
      );

      await _analytics.logEvent(
        name: 'user_behavior',
        parameters: {
          'feature_used': 'dashboard',
          'time_spent': 300,
          'user_segment': 'active',
        },
      );

      print('✅ Analytics events sent successfully');
      return {
        'status': 'SUCCESS',
        'events_sent': 3,
        'timestamp': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      print('❌ Analytics error: $e');
      return {
        'status': 'ERROR',
        'error': e.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      };
    }
  }

  /// Run full Firebase test suite
  static Future<Map<String, dynamic>> runFullTest() async {
    print('🚀 Running Full Firebase Test Suite...');
    
    final testResults = <String, dynamic>{
      'start_time': DateTime.now().toIso8601String(),
      'tests': {},
    };

    // Test 1: Connection
    print('\n📡 Testing Firebase Connection...');
    testResults['tests']['connection'] = await testFirebaseConnection();

    // Test 2: Mock Transactions
    print('\n💰 Testing Transaction Data Flow...');
    testResults['tests']['transactions'] = await sendMockTransactions();

    // Test 3: Mock Accounts
    print('\n🏦 Testing Account Data Flow...');
    testResults['tests']['accounts'] = await sendMockAccounts();

    // Test 4: Analytics
    print('\n📊 Testing Analytics Flow...');
    testResults['tests']['analytics'] = await sendMockAnalytics();

    testResults['end_time'] = DateTime.now().toIso8601String();
    testResults['total_duration'] = DateTime.parse(testResults['end_time'])
        .difference(DateTime.parse(testResults['start_time']))
        .inMilliseconds;

    print('\n✨ Full Firebase Test Completed!');
    print('📋 Test Summary:');
    print('   - Connection Test: ${testResults['tests']['connection']['tests']?.keys.length ?? 0} checks');
    print('   - Transactions: ${(testResults['tests']['transactions'] as List).length} sent');
    print('   - Accounts: ${(testResults['tests']['accounts'] as List).length} sent');
    print('   - Analytics: ${testResults['tests']['analytics']['status']}');
    print('   - Duration: ${testResults['total_duration']}ms');

    return testResults;
  }

  /// Test user authentication flow
  static Future<Map<String, dynamic>> testAuthFlow() async {
    print('🔐 Testing Authentication Flow...');
    
    try {
      // Create test user
      final userResult = await createTestUser();
      if (userResult['status'] != 'SUCCESS') {
        return userResult;
      }

      final testEmail = userResult['email'];
      final testPassword = userResult['password'];

      // Test login
      final loginResult = await AuthService.login(testEmail, testPassword);
      
      if (loginResult['success'] as bool) {
        print('✅ Login successful');
        
        // Get user data
        final userData = await AuthService.getCurrentUser();
        
        return {
          'status': 'SUCCESS',
          'test_user': userResult,
          'login_success': true,
          'user_data': userData,
          'timestamp': DateTime.now().toIso8601String(),
        };
      } else {
        print('❌ Login failed');
        return {
          'status': 'FAILED',
          'test_user': userResult,
          'login_success': false,
          'error': 'Login failed',
        };
      }
    } catch (e) {
      print('❌ Auth flow error: $e');
      return {
        'status': 'ERROR',
        'error': e.toString(),
      };
    }
  }

  /// Clear test data (cleanup)
  static Future<void> clearTestData() async {
    print('🧹 Cleaning up test data...');
    
    try {
      // Clear test transactions
      await TransactionService.clearAllTransactions();
      
      // Clear test accounts
      await AccountStorageService.clearAllAccounts();
      
      // Remove test document
      await _firestore.collection('test').doc('connection').delete();
      
      print('✅ Test data cleared');
    } catch (e) {
      print('❌ Cleanup error: $e');
    }
  }
}

