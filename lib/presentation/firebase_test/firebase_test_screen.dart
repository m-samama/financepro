import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/app_export.dart';
import '../../core/services/firebase_test_service.dart';
import '../../theme/app_theme.dart';

class FirebaseTestScreen extends StatefulWidget {
  const FirebaseTestScreen({Key? key}) : super(key: key);

  @override
  State<FirebaseTestScreen> createState() => _FirebaseTestScreenState();
}

class _FirebaseTestScreenState extends State<FirebaseTestScreen> {
  bool _isRunningTest = false;
  Map<String, dynamic>? _testResults;
  String _currentTest = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.lightTheme.appBarTheme.backgroundColor,
        title: Text(
          'Firebase Test Suite',
          style: AppTheme.lightTheme.appBarTheme.titleTextStyle,
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue.shade600, Colors.blue.shade800],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.science, color: Colors.white, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'Firebase Data Flow Testing',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Test Firebase connectivity and data flow with mock data. Check your Firebase console to verify data arrives correctly.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 24),

            // Test Buttons
            _buildTestSection(),

            SizedBox(height: 24),

            // Current Test Status
            if (_isRunningTest) _buildRunningTestStatus(),

            SizedBox(height: 24),

            // Test Results
            if (_testResults != null) _buildTestResults(),
          ],
        ),
      ),
    );
  }

  Widget _buildTestSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Available Tests',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800],
          ),
        ),
        SizedBox(height: 16),

        // Full Test Suite
        _buildTestButton(
          title: 'Run Full Test Suite',
          description: 'Complete Firebase test with auth, transactions, accounts & analytics',
          icon: Icons.rocket_launch,
          color: Colors.green,
          onPressed: _isRunningTest ? null : _runFullTest,
        ),

        SizedBox(height: 12),

        // Connection Test
        _buildTestButton(
          title: 'Test Firebase Connection',
          description: 'Check Firebase Auth, Firestore & Analytics connectivity',
          icon: Icons.wifi,
          color: Colors.blue,
          onPressed: _isRunningTest ? null : _testConnection,
        ),

        SizedBox(height: 12),

        // Auth Test
        _buildTestButton(
          title: 'Test Authentication Flow',
          description: 'Create test user and verify login process',
          icon: Icons.person_add,
          color: Colors.purple,
          onPressed: _isRunningTest ? null : _testAuth,
        ),

        SizedBox(height: 12),

        // Mock Data Test
        _buildTestButton(
          title: 'Send Mock Transactions',
          description: 'Send 5 sample transactions to Firebase',
          icon: Icons.attach_money,
          color: Colors.orange,
          onPressed: _isRunningTest ? null : _sendMockTransactions,
        ),

        SizedBox(height: 12),

        // Mock Accounts Test
        _buildTestButton(
          title: 'Send Mock Accounts',
          description: 'Send 4 sample accounts to Firebase',
          icon: Icons.account_balance,
          color: Colors.teal,
          onPressed: _isRunningTest ? null : _sendMockAccounts,
        ),

        SizedBox(height: 12),

        // Analytics Test
        _buildTestButton(
          title: 'Test Analytics Events',
          description: 'Send sample analytics events to Firebase',
          icon: Icons.analytics,
          color: Colors.indigo,
          onPressed: _isRunningTest ? null : _testAnalytics,
        ),

        SizedBox(height: 24),

        // Clear Data Button
        _buildTestButton(
          title: 'Clear Test Data',
          description: 'Remove all test data from Firebase (cleanup)',
          icon: Icons.delete_sweep,
          color: Colors.red,
          onPressed: _isRunningTest ? null : _clearTestData,
        ),
      ],
    );
  }

  Widget _buildTestButton({
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      child: Material(
        elevation: 2,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: onPressed != null ? Colors.grey[800] : Colors.grey[400],
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 14,
                          color: onPressed != null ? Colors.grey[600] : Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                ),
                if (onPressed != null)
                  Icon(Icons.arrow_forward_ios, color: color, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRunningTestStatus() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Running Test...',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[800],
                  ),
                ),
                if (_currentTest.isNotEmpty)
                  Text(
                    _currentTest,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.blue[600],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestResults() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description, color: Colors.grey[700]),
              SizedBox(width: 8),
              Text(
                'Test Results',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
              Spacer(),
              IconButton(
                icon: Icon(Icons.copy, size: 20),
                onPressed: () => _copyResults(),
                tooltip: 'Copy Results',
              ),
            ],
          ),
          SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                _formatResults(_testResults!),
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: Colors.green[300],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatResults(Map<String, dynamic> results) {
    // Pretty print JSON results
    return results.toString().replaceAllMapped(
      RegExp(r'([{},:])'),
      (match) => '${match.group(1)}\n',
    );
  }

  void _copyResults() {
    if (_testResults != null) {
      Clipboard.setData(ClipboardData(text: _testResults.toString()));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Test results copied to clipboard'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _runFullTest() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Running full Firebase test suite...';
      _testResults = null;
    });

    try {
      final results = await FirebaseTestService.runFullTest();
      setState(() {
        _testResults = results;
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Full test suite completed! Check Firebase console for data.');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Test failed: ${e.toString()}');
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Testing Firebase connection...';
      _testResults = null;
    });

    try {
      final results = await FirebaseTestService.testFirebaseConnection();
      setState(() {
        _testResults = results;
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Connection test completed!');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Connection test failed: ${e.toString()}');
    }
  }

  Future<void> _testAuth() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Testing authentication flow...';
      _testResults = null;
    });

    try {
      final results = await FirebaseTestService.testAuthFlow();
      setState(() {
        _testResults = results;
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Authentication test completed!');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Auth test failed: ${e.toString()}');
    }
  }

  Future<void> _sendMockTransactions() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Sending mock transactions...';
      _testResults = null;
    });

    try {
      final results = await FirebaseTestService.sendMockTransactions();
      setState(() {
        _testResults = {'transactions': results};
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Mock transactions sent! Check Firestore console.');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Transaction test failed: ${e.toString()}');
    }
  }

  Future<void> _sendMockAccounts() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Sending mock accounts...';
      _testResults = null;
    });

    try {
      final results = await FirebaseTestService.sendMockAccounts();
      setState(() {
        _testResults = {'accounts': results};
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Mock accounts sent! Check Firestore console.');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Account test failed: ${e.toString()}');
    }
  }

  Future<void> _testAnalytics() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Sending analytics events...';
      _testResults = null;
    });

    try {
      final results = await FirebaseTestService.sendMockAnalytics();
      setState(() {
        _testResults = results;
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Analytics events sent! Check Firebase Analytics console.');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Analytics test failed: ${e.toString()}');
    }
  }

  Future<void> _clearTestData() async {
    setState(() {
      _isRunningTest = true;
      _currentTest = 'Clearing test data...';
    });

    try {
      await FirebaseTestService.clearTestData();
      setState(() {
        _testResults = {'status': 'Test data cleared successfully'};
        _currentTest = '';
        _isRunningTest = false;
      });
      
      _showSuccessMessage('Test data cleared successfully!');
    } catch (e) {
      setState(() {
        _testResults = {'error': e.toString()};
        _currentTest = '';
        _isRunningTest = false;
      });
      _showErrorMessage('Clear data failed: ${e.toString()}');
    }
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 4),
      ),
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 5),
      ),
    );
  }
}
