import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_export.dart';
import '../../core/services/account_storage_service.dart';
import './widgets/expense_summary_card_widget.dart';
import './widgets/quick_actions_widget.dart';
import './widgets/quick_stats_card_widget.dart';
import './widgets/recent_transactions_widget.dart';
import './widgets/spending_chart_widget.dart';
import './widgets/full_repayment_timeframe_widget.dart';
import '../account_management/account_management.dart';
import '../common/welcome_modal.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with TickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  bool _isExpenseVisible = true;
  bool _isRefreshing = false;
  final ScrollController _scrollController = ScrollController();

  // Add a ValueNotifier to listen for changes in total monthly expenses
  late ValueNotifier<double> _totalMonthlyExpensesNotifier;
  
  // Add a key for the ExpenseSummaryCardWidget to force rebuild
  Key _expenseSummaryKey = UniqueKey();
  
  // Track if welcome modal has been shown in this session
  bool _hasShownWelcomeModal = false;

  void _loadDebtAccountsData() async {
    try {
      final creditCards = await AccountStorageService.getAccountsByType('Credit Card');
      final loans = await AccountStorageService.getAccountsByType('Loan');
      
      print('=== Loading Debt Accounts Data ===');
      print('Loaded credit cards: ${creditCards.length}');
      print('Loaded loans: ${loans.length}');
      
      if (creditCards.isNotEmpty) {
        print('Credit card details:');
        for (int i = 0; i < creditCards.length; i++) {
          final card = creditCards[i];
          print('  Card ${i + 1}: ${card['accountName']} - Balance: \$${card['currentBalance']} - APR: ${card['interestRate']}%');
        }
      }
      
      final allDebtAccounts = [...creditCards, ...loans];
      
      // Calculate dynamic dashboard data
      double totalMonthlyExpenses = _calculateTotalMonthlyExpenses(allDebtAccounts);
      double totalDebt = _calculateTotalDebt(allDebtAccounts);
      double totalMonthlyInterest = _calculateTotalMonthlyInterest(allDebtAccounts);
      
      setState(() {
        debtAccounts = allDebtAccounts;
        this.creditCards = creditCards; // Store all credit cards
        // Select the first credit card for repayment calculations, or first loan if no credit cards
        primaryCreditCard = creditCards.isNotEmpty ? creditCards.first : loans.isNotEmpty ? loans.first : null;
        
        // Update dashboard data with calculated values
        dashboardData["totalMonthlyExpenses"] = totalMonthlyExpenses;
        dashboardData["totalDebt"] = totalDebt;
        dashboardData["monthlyInterest"] = totalMonthlyInterest;
        dashboardData["upcomingPayments"] = allDebtAccounts.length; // Count of all debt accounts
        
        // Force rebuild of ExpenseSummaryCardWidget
        _expenseSummaryKey = UniqueKey();
        
        print('=== Dashboard Data Updated ===');
        print('Total monthly expenses: \$${totalMonthlyExpenses}');
        print('Total debt: \$${totalDebt}');
        print('Monthly interest: \$${totalMonthlyInterest}');
        print('Upcoming payments: ${allDebtAccounts.length}');
        print('=== End Dashboard Data Updated ===');
        
        // Update quick stats with calculated values
        _updateQuickStats(allDebtAccounts);
      });
      
      // Update the ValueNotifier to trigger listeners
      _totalMonthlyExpensesNotifier.value = totalMonthlyExpenses;
      
      if (primaryCreditCard != null) {
        print('Selected account for repayment: ${primaryCreditCard!['accountName']}');
        print('Selected account balance: \$${primaryCreditCard!['currentBalance']}');
        print('Selected account APR: ${primaryCreditCard!['interestRate']}%');
        print('Selected account data: $primaryCreditCard');
      } else {
        print('No debt accounts found');
      }
      print('=== End Loading Debt Accounts Data ===');
    } catch (e) {
      print('Error loading debt account data: $e');
      setState(() {
        debtAccounts = [];
        primaryCreditCard = null;
        creditCards = [];
        dashboardData["totalMonthlyExpenses"] = 0.0;
        dashboardData["totalDebt"] = 0.0;
        dashboardData["monthlyInterest"] = 0.0;
        dashboardData["upcomingPayments"] = 0;
        _expenseSummaryKey = UniqueKey();
      });
      _totalMonthlyExpensesNotifier.value = 0.0;
      _updateQuickStats([]);
    }
  }

  // Dynamic dashboard data that will be calculated from real account data
  Map<String, dynamic> dashboardData = {
    "totalMonthlyExpenses": 0.0,
    "upcomingPayments": 0,
    "totalDebt": 0.0,
    "monthlyInterest": 0.0,
    "lastSynced": "2 minutes ago",
    "isOffline": false,
  };

  // Will be populated with real user data from storage
  Map<String, dynamic>? primaryCreditCard;
  List<Map<String, dynamic>> debtAccounts = [];
  List<Map<String, dynamic>> creditCards = [];

  final List<Map<String, dynamic>> recentTransactions = [
    {
      "id": 1,
      "merchant": "Starbucks Coffee",
      "amount": -5.47,
      "category": "Food & Dining",
      "categoryIcon": "local_cafe",
      "account": "Chase Freedom",
      "date": "Today, 2:30 PM",
      "isDebit": true,
    },
    {
      "id": 2,
      "merchant": "Shell Gas Station",
      "amount": -42.15,
      "category": "Gas & Fuel",
      "categoryIcon": "local_gas_station",
      "account": "Navy Fed Visa",
      "date": "Today, 11:45 AM",
      "isDebit": true,
    },
    {
      "id": 3,
      "merchant": "Salary Deposit",
      "amount": 3250.00,
      "category": "Income",
      "categoryIcon": "account_balance_wallet",
      "account": "USAA Checking",
      "date": "Yesterday, 9:00 AM",
      "isDebit": false,
    },
    {
      "id": 4,
      "merchant": "Amazon Purchase",
      "amount": -89.99,
      "category": "Shopping",
      "categoryIcon": "shopping_cart",
      "account": "Discover Card",
      "date": "Yesterday, 3:15 PM",
      "isDebit": true,
    },
    {
      "id": 5,
      "merchant": "Netflix Subscription",
      "amount": -15.99,
      "category": "Entertainment",
      "categoryIcon": "movie",
      "account": "Chase Freedom",
      "date": "Dec 28, 2024",
      "isDebit": true,
    },
  ];

  // Dynamic quick stats that will be updated with real data
  List<Map<String, dynamic>> quickStats = [
    {
      "title": "Upcoming Payments",
      "value": "0",
      "subtitle": "Due this week",
      "icon": "schedule",
      "color": "warning",
    },
    {
      "title": "Total Debt",
      "value": "\$0",
      "subtitle": "Across all accounts",
      "icon": "credit_card",
      "color": "error",
    },
    {
      "title": "Monthly Interest",
      "value": "\$0",
      "subtitle": "This month",
      "icon": "trending_up",
      "color": "primary",
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 8, vsync: this);
    _totalMonthlyExpensesNotifier = ValueNotifier<double>(0.0);
    WidgetsBinding.instance.addObserver(this);
    
    // Set up listener for account clearing events
    AccountStorageService.addAccountsClearedCallback(_handleAccountsCleared);
    
    // Load data after the widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDebtAccountsData();
      _checkAndShowWelcomeModal();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _scrollController.dispose();
    _totalMonthlyExpensesNotifier.dispose();
    
    // Remove listener for account clearing events
    AccountStorageService.removeAccountsClearedCallback(_handleAccountsCleared);
    
    super.dispose();
  }

  /// Check if welcome modal should be shown and display it
  Future<void> _checkAndShowWelcomeModal() async {
    // Only show once per session
    if (_hasShownWelcomeModal) {
      debugPrint('⏭️ [Dashboard] Welcome modal already shown this session');
      return;
    }

    try {
      // Check if modal has been shown before (persistent storage)
      final prefs = await SharedPreferences.getInstance();
      final hasSeenModal = prefs.getBool('seen_welcome_modal') ?? false;

      if (hasSeenModal) {
        debugPrint('✅ [Dashboard] User has already seen welcome modal');
        return;
      }

      // Mark as shown for this session
      _hasShownWelcomeModal = true;

      // Add a small delay so dashboard renders smoothly first
      await Future.delayed(const Duration(milliseconds: 800));

      if (!mounted) return;

      debugPrint('🎉 [Dashboard] Showing welcome modal for first-time user');
      
      // Show the welcome modal
      await showWelcomeModal(context);
      
      debugPrint('✅ [Dashboard] Welcome modal dismissed');
    } catch (e) {
      debugPrint('⚠️ [Dashboard] Error checking/showing welcome modal: $e');
      // Fail silently - don't block the app if modal has issues
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Refresh data when app becomes active (e.g., returning from account management)
      print('=== App resumed, refreshing debt account data ===');
      _loadDebtAccountsData();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh data when dependencies change (e.g., when returning from account management)
    _loadDebtAccountsData();
  }

  // Enhanced refresh method with better error handling and notifications
  void _refreshData() async {
    print('=== Forcing refresh of debt account data ===');
    print('Current primaryCreditCard before refresh: ${primaryCreditCard?['accountName']}');
    print('Current credit cards count before refresh: ${creditCards.length}');
    
    // Show loading state
    setState(() {
      _isRefreshing = true;
    });
    
    try {
      _loadDebtAccountsData();
    } catch (e) {
      print('Error during refresh: $e');
    } finally {
      setState(() {
        _isRefreshing = false;
      });
    }
    
    print('=== End forcing refresh ===');
  }

  /// Calculate total monthly expenses from credit cards and loans
  /// Now accepts accounts as parameter for more predictable calculations
  double _calculateTotalMonthlyExpenses([List<Map<String, dynamic>>? accounts]) {
    double total = 0.0;
    final accountsToUse = accounts ?? debtAccounts;
    
    print('=== Calculating Total Monthly Expenses ===');
    print('Using ${accountsToUse.length} accounts for calculation');
    
    // Calculate from provided accounts to ensure consistency and include all accounts
    for (var account in accountsToUse) {
      String accountType = account["type"] as String? ?? "";
      
      if (accountType == "Credit Card") {
        // Sum minimum payments from credit cards
        double minimumPayment = (account["minimumPayment"] as num?)?.toDouble() ?? 0.0;
        total += minimumPayment;
        print('Credit card: ${account["accountName"]} - Min payment: \$${minimumPayment}');
      } else if (accountType == "Loan") {
        // Sum monthly payments from loans
        double monthlyPayment = (account["monthlyPayment"] as num?)?.toDouble() ?? 0.0;
        total += monthlyPayment;
        print('Loan: ${account["accountName"]} - Monthly payment: \$${monthlyPayment}');
      }
    }
    
    print('Total monthly expenses: \$${total}');
    print('=== End Calculating Total Monthly Expenses ===');
    
    return total;
  }

  /// Calculate total debt across all debt accounts
  double _calculateTotalDebt([List<Map<String, dynamic>>? accounts]) {
    double total = 0.0;
    final accountsToUse = accounts ?? debtAccounts;
    
    for (var account in accountsToUse) {
      double balance = (account["currentBalance"] as num?)?.toDouble() ?? 0.0;
      total += balance;
    }
    
    return total;
  }

  /// Calculate total monthly interest across all debt accounts
  double _calculateTotalMonthlyInterest([List<Map<String, dynamic>>? accounts]) {
    double total = 0.0;
    final accountsToUse = accounts ?? debtAccounts;
    
    for (var account in accountsToUse) {
      double balance = (account["currentBalance"] as num?)?.toDouble() ?? 0.0;
      double interestRate = (account["interestRate"] as num?)?.toDouble() ?? 0.0;
      double monthlyInterest = (balance * interestRate) / 1200; // Convert annual rate to monthly
      total += monthlyInterest;
    }
    
    return total;
  }

  /// Update quick stats with calculated values
  void _updateQuickStats([List<Map<String, dynamic>>? accounts]) {
    final accountsToUse = accounts ?? debtAccounts;
    double totalDebt = _calculateTotalDebt(accountsToUse);
    double totalMonthlyInterest = _calculateTotalMonthlyInterest(accountsToUse);
    
    quickStats = [
      {
        "title": "Upcoming Payments",
        "value": "${accountsToUse.length}",
        "subtitle": "Due this week",
        "icon": "schedule",
        "color": "warning",
      },
      {
        "title": "Total Debt",
        "value": "\$${totalDebt.toStringAsFixed(0)}",
        "subtitle": "Across all accounts",
        "icon": "credit_card",
        "color": "error",
      },
      {
        "title": "Monthly Interest",
        "value": "\$${totalMonthlyInterest.toStringAsFixed(0)}",
        "subtitle": "This month",
        "icon": "trending_up",
        "color": "primary",
      },
    ];
  }

  Future<void> _handleRefresh() async {
    setState(() {
      _isRefreshing = true;
    });

    try {
      _loadDebtAccountsData();
      // Simulate network call
      await Future.delayed(const Duration(seconds: 1));
    } catch (e) {
      print('Error during manual refresh: $e');
    } finally {
      setState(() {
        _isRefreshing = false;
      });
    }
  }

  // Handle accounts cleared event
  void _handleAccountsCleared() {
    print('=== Accounts cleared event received, refreshing dashboard ===');
    // Schedule the update for the next frame to ensure proper context
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          // Reset all data to empty state
          debtAccounts = [];
          creditCards = [];
          primaryCreditCard = null;
          
          // Reset dashboard data
          dashboardData = {
            "totalMonthlyExpenses": 0.0,
            "totalDebt": 0.0,
            "monthlyInterest": 0.0,
            "upcomingPayments": 0,
          };
          
          // Reset quick stats
          quickStats = [
            {
              "title": "Upcoming Payments",
              "value": "0",
              "subtitle": "Due this week",
              "icon": "schedule",
              "color": "warning",
            },
            {
              "title": "Total Debt",
              "value": "\$0",
              "subtitle": "Across all accounts",
              "icon": "credit_card",
              "color": "error",
            },
            {
              "title": "Monthly Interest",
              "value": "\$0",
              "subtitle": "This month",
              "icon": "trending_up",
              "color": "primary",
            },
          ];
          
          // Force rebuild of ExpenseSummaryCardWidget
          _expenseSummaryKey = UniqueKey();
          
          // Update the ValueNotifier
          _totalMonthlyExpensesNotifier.value = 0.0;
        });
        
        print('=== Dashboard reset to empty state ===');
      }
    });
  }

  void _showQuickActionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.lightTheme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: EdgeInsets.all(4.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12.w,
              height: 0.5.h,
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(height: 3.h),
            Text(
              'Quick Actions',
              style: AppTheme.lightTheme.textTheme.titleLarge,
            ),
            SizedBox(height: 3.h),
            _buildQuickActionItem(
              icon: 'account_balance',
              title: 'New Account',
              subtitle: 'Add credit card or bank account',
              onTap: () async {
                Navigator.pop(context);
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AccountManagement(
                      onAccountCreated: _refreshData,
                      onAccountDeleted: _refreshData,
                    ),
                  ),
                );
                // Refresh data after returning from account management
                if (result != null || mounted) {
                  _refreshData();
                }
              },
            ),
            // MODIFICATION: Wrapped 'New Transaction' in a Stack for the "Coming Soon" overlay
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                // The original item, with onTap disabled
                _buildQuickActionItem(
                  icon: 'add',
                  title: 'New Transaction',
                  subtitle: 'Add income or expense',
                  onTap: () {}, // Disabled tap action
                ),

                // The "Coming Soon" overlay
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 0.5.h),
                      decoration: BoxDecoration(
                        color: AppTheme.lightTheme.colorScheme.scrim.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          'Coming Soon',
                          style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                // The original item, with onTap disabled
                _buildQuickActionItem(
                  icon: 'camera_alt',
                  title: 'Scan Receipt',
                  subtitle: 'Capture expense from receipt',
                  onTap: () {}, // Disabled tap action
                ),

                // The "Coming Soon" overlay
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 0.5.h),
                      decoration: BoxDecoration(
                        color: AppTheme.lightTheme.colorScheme.scrim.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          'Coming Soon',
                          style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                            color: AppTheme.lightTheme.colorScheme.onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 2.h),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionItem({
    required String icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        width: 12.w,
        height: 6.h,
        decoration: BoxDecoration(
          color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: CustomIconWidget(
          iconName: icon,
          color: AppTheme.lightTheme.colorScheme.primary,
          size: 24,
        ),
      ),
      title: Text(
        title,
        style: AppTheme.lightTheme.textTheme.titleMedium,
      ),
      subtitle: Text(
        subtitle,
        style: AppTheme.lightTheme.textTheme.bodySmall,
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false, // Prevent back button to onboarding
        backgroundColor: Color(0xFF70A1C0),
        elevation: 0,
        title: Row(
          children: [
            CustomIconWidget(
              iconName: 'account_balance_wallet',
              color: AppTheme.lightTheme.colorScheme.onPrimary,
              size: 24,
            ),
            SizedBox(width: 2.w),
            Text(
              'ProsperPro',
              style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: EdgeInsets.only(right: 4.w),
            child: Row(
              children: [
                CustomIconWidget(
                  iconName: 'security',
                  color: AppTheme.getSuccessColor(),
                  size: 16,
                ),
                SizedBox(width: 1.w),
                Text(
                  'Secure',
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onPrimary,
                    fontSize: 10.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.lightTheme.colorScheme.onPrimary,
          labelColor: AppTheme.lightTheme.colorScheme.onPrimary,
          unselectedLabelColor:
              AppTheme.lightTheme.colorScheme.onPrimary.withValues(alpha: 0.7),
          labelStyle: AppTheme.lightTheme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: AppTheme.lightTheme.textTheme.labelMedium,
          isScrollable: true,
           tabAlignment: TabAlignment.start, // Align tabs to start (left)
            padding: EdgeInsets.zero,
          tabs: const [
            Tab(text: 'Dashboard'),
            Tab(text: 'Accounts'),
            Tab(text: 'Rewards'),
            Tab(text: 'Reports'),
            Tab(text: 'ProsperPal'),
            Tab(text: 'Settings'),
            // COMMENTED OUT: Coming Soon tabs
            // Tab(text: 'Coming Soon\nTransactions'),
            // Tab(text: 'Coming Soon\nLearning Center'),
          ],
          onTap: (index) async {
            HapticFeedback.lightImpact();
            switch (index) {
              case 1:
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AccountManagement(
                      onAccountCreated: _refreshData,
                      onAccountDeleted: _refreshData,
                    ),
                  ),
                );
                // Reset tab to Dashboard and refresh data after returning
                if (mounted) {
                  _tabController.animateTo(0);
                  if (result != null) {
                    _refreshData();
                  }
                }
                break;
              case 2:
                Navigator.pushNamed(context, '/rewards').then((_) {
                  if (mounted) _tabController.animateTo(0);
                });
                break;
              case 3:
                Navigator.pushNamed(context, '/financial-reports').then((_) {
                  if (mounted) _tabController.animateTo(0);
                });
                break;
              case 4:
                Navigator.pushNamed(context, AppRoutes.prosperPal).then((_) {
                  if (mounted) _tabController.animateTo(0);
                });
                break;
              case 5:
                Navigator.pushNamed(context, '/settings').then((_) {
                  if (mounted) _tabController.animateTo(0);
                });
                break;
              // COMMENTED OUT: Navigation handlers for Coming Soon tabs
              // case 6:
              //   Navigator.pushNamed(context, '/add-transaction').then((_) {
              //     if (mounted) _tabController.animateTo(0);
              //   });
              //   break;
              // case 7:
              //   Navigator.pushNamed(context, '/add-learning-center').then((_) {
              //     if (mounted) _tabController.animateTo(0);
              //   });
              //   break;
            }
          },
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        color: AppTheme.lightTheme.colorScheme.primary,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sync Status
              if (dashboardData["isOffline"] == true || _isRefreshing)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                  color: _isRefreshing
                      ? AppTheme.getSuccessColor().withValues(alpha: 0.1)
                      : AppTheme.getWarningColor().withValues(alpha: 0.1),
                  child: Row(
                    children: [
                      CustomIconWidget(
                        iconName: _isRefreshing ? 'sync' : 'wifi_off',
                        color: _isRefreshing
                            ? AppTheme.getSuccessColor()
                            : AppTheme.getWarningColor(),
                        size: 16,
                      ),
                      SizedBox(width: 2.w),
                      Text(
                        _isRefreshing
                            ? 'Syncing data...'
                            : 'Offline - Last synced: ${dashboardData["lastSynced"]}',
                        style:
                            AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                          color: _isRefreshing
                              ? AppTheme.getSuccessColor()
                              : AppTheme.getWarningColor(),
                        ),
                      ),
                    ],
                  ),
                ),

              SizedBox(height: 2.h),

              // Total Monthly Expenses Card with ValueListenableBuilder for automatic updates
              ValueListenableBuilder<double>(
                valueListenable: _totalMonthlyExpensesNotifier,
                builder: (context, totalExpenses, child) {
                  return ExpenseSummaryCardWidget(
                    key: _expenseSummaryKey,
                    totalExpenses: totalExpenses,
                    isVisible: _isExpenseVisible,
                    onVisibilityToggle: () {
                      setState(() {
                        _isExpenseVisible = !_isExpenseVisible;
                      });
                    },
                  );
                },
              ),

              SizedBox(height: 2.h),

              // Quick Stats Cards
              SizedBox(
                height: 27.h,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: 2.w),
                  itemCount: quickStats.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2.w),
                      child: QuickStatsCardWidget(
                        title: quickStats[index]["title"],
                        value: quickStats[index]["value"],
                        subtitle: quickStats[index]["subtitle"],
                        icon: quickStats[index]["icon"],
                        colorType: quickStats[index]["color"],
                      ),
                    );
                  },
                ),
              ),

              SizedBox(height: 3.h),

              // Full Repayment Timeframe Chart
              FullRepaymentTimeframeWidget(
                key: ValueKey('credit-cards-${creditCards.length}-${primaryCreditCard?['id'] ?? 'no-account'}'),
                accountData: primaryCreditCard,
                allCreditCards: creditCards,
              ),

              SizedBox(height: 3.h),

              // COMMENTED OUT: Weekly Spending Trend card
              // // Spending Chart
              // SpendingChartWidget(),
              //
              // SizedBox(height: 3.h),

              // COMMENTED OUT: Recent Transactions card
              // // Recent Transactions
              // Padding(
              //   padding: EdgeInsets.symmetric(horizontal: 4.w),
              //   child: Row(
              //     mainAxisAlignment: MainAxisAlignment.spaceBetween,
              //     children: [
              //       Text(
              //         'Recent Transactions',
              //         style: AppTheme.lightTheme.textTheme.titleLarge,
              //       ),
              //       TextButton(
              //         onPressed: () {
              //           Navigator.pushNamed(context, '/add-transaction');
              //         },
              //         child: Text('View All'),
              //       ),
              //     ],
              //   ),
              // ),
              //
              // SizedBox(height: 1.h),
              //
              // RecentTransactionsWidget(
              //   transactions: recentTransactions,
              //   onTransactionTap: (transaction) {
              //     // Handle transaction tap
              //   },
              //   onTransactionLongPress: (transaction) {
              //     _showTransactionContextMenu(transaction);
              //   },
              // ),
              //
              // SizedBox(height: 2.h),

              // COMMENTED OUT: Quick Actions card
              // // Quick Actions
              // QuickActionsWidget(
              //   onAddExpense: () =>
              //       Navigator.pushNamed(context, '/add-transaction'),
              //   onPayBill: () async {
              //     final result = await Navigator.push(
              //       context,
              //       MaterialPageRoute(
              //         builder: (context) => AccountManagement(
              //           onAccountCreated: _refreshData,
              //           onAccountDeleted: _refreshData,
              //         ),
              //       ),
              //     );
              //     // Refresh data when returning from account management
              //     if (result != null || mounted) {
              //       _refreshData();
              //     }
              //   },
              //   onViewBudget: () =>
              //       Navigator.pushNamed(context, '/financial-reports'),
              // ),

              SizedBox(height: 10.h), // Bottom padding for FAB
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showQuickActionSheet,
        backgroundColor: AppTheme.lightTheme.colorScheme.tertiary,
        child: CustomIconWidget(
          iconName: 'add',
          color: AppTheme.lightTheme.colorScheme.onTertiary,
          size: 24,
        ),
      ),
    );
  }

  void _showTransactionContextMenu(Map<String, dynamic> transaction) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.lightTheme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: EdgeInsets.all(4.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12.w,
              height: 0.5.h,
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(height: 2.h),
            Text(
              transaction["merchant"],
              style: AppTheme.lightTheme.textTheme.titleMedium,
            ),
            SizedBox(height: 2.h),
            _buildContextMenuItem(
              icon: 'edit',
              title: 'Edit Transaction',
              onTap: () => Navigator.pop(context),
            ),
            _buildContextMenuItem(
              icon: 'category',
              title: 'Categorize',
              onTap: () => Navigator.pop(context),
            ),
            _buildContextMenuItem(
              icon: 'call_split',
              title: 'Split Transaction',
              onTap: () => Navigator.pop(context),
            ),
            _buildContextMenuItem(
              icon: 'delete',
              title: 'Delete',
              onTap: () => Navigator.pop(context),
              isDestructive: true,
            ),
            SizedBox(height: 2.h),
          ],
        ),
      ),
    );
  }

  Widget _buildContextMenuItem({
    required String icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: CustomIconWidget(
        iconName: icon,
        color: isDestructive
            ? AppTheme.getErrorColor()
            : AppTheme.lightTheme.colorScheme.onSurface,
        size: 24,
      ),
      title: Text(
        title,
        style: AppTheme.lightTheme.textTheme.bodyLarge?.copyWith(
          color: isDestructive
              ? AppTheme.getErrorColor()
              : AppTheme.lightTheme.colorScheme.onSurface,
        ),
      ),
      onTap: onTap,
    );
  }
}