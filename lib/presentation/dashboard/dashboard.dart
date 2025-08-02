import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/services/account_storage_service.dart';
import './widgets/expense_summary_card_widget.dart';
import './widgets/quick_actions_widget.dart';
import './widgets/quick_stats_card_widget.dart';
import './widgets/recent_transactions_widget.dart';
import './widgets/spending_chart_widget.dart';
import './widgets/full_repayment_timeframe_widget.dart';
import '../account_management/account_management.dart';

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
      
      setState(() {
        debtAccounts = allDebtAccounts;
        this.creditCards = creditCards; // Store all credit cards
        // Select the first credit card for repayment calculations, or first loan if no credit cards
        primaryCreditCard = creditCards.isNotEmpty ? creditCards.first : loans.isNotEmpty ? loans.first : null;
      });
      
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
      });
    }
  }

  // Mock data for dashboard
  final Map<String, dynamic> dashboardData = {
    "totalMonthlyExpenses": 2847.32,
    "upcomingPayments": 3,
    "totalDebt": 45230.00,
    "monthlyInterest": 734.00,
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

  final List<Map<String, dynamic>> quickStats = [
    {
      "title": "Upcoming Payments",
      "value": "3",
      "subtitle": "Due this week",
      "icon": "schedule",
      "color": "warning",
    },
    {
      "title": "Total Debt",
      "value": "\$45,230",
      "subtitle": "Across all accounts",
      "icon": "credit_card",
      "color": "error",
    },
    {
      "title": "Monthly Interest",
      "value": "\$734",
      "subtitle": "This month",
      "icon": "trending_up",
      "color": "primary",
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _loadDebtAccountsData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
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

  // Add a method to force refresh when returning from account creation or deletion
  void _refreshData() {
    print('=== Forcing refresh of debt account data ===');
    print('Current primaryCreditCard before refresh: ${primaryCreditCard?['accountName']}');
    print('Current credit cards count before refresh: ${creditCards.length}');
    _loadDebtAccountsData();
    print('=== End forcing refresh ===');
  }

  Future<void> _handleRefresh() async {
    setState(() {
      _isRefreshing = true;
    });

    // Simulate network call
    await Future.delayed(const Duration(seconds: 2));

    setState(() {
      _isRefreshing = false;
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
              icon: 'add',
              title: 'New Transaction',
              subtitle: 'Add income or expense',
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/add-transaction');
              },
            ),
            _buildQuickActionItem(
              icon: 'account_balance',
              title: 'New Account',
              subtitle: 'Add credit card or bank account',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AccountManagement(
                      onAccountCreated: _refreshData,
                      onAccountDeleted: _refreshData,
                    ),
                  ),
                );
              },
            ),
            _buildQuickActionItem(
              icon: 'camera_alt',
              title: 'Scan Receipt',
              subtitle: 'Capture expense from receipt',
              onTap: () {
                Navigator.pop(context);
                // Handle receipt scanning
              },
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
        backgroundColor: AppTheme.lightTheme.colorScheme.primary,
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
              'FinanceTracker Pro',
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
          tabs: const [
            Tab(text: 'Dashboard'),
            Tab(text: 'Accounts'),
            Tab(text: 'Transactions'),
            Tab(text: 'Reports'),
            Tab(text: 'Settings'),
          ],
          onTap: (index) {
            switch (index) {
              case 1:
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AccountManagement(
                      onAccountCreated: _refreshData,
                      onAccountDeleted: _refreshData,
                    ),
                  ),
                );
                break;
              case 2:
                Navigator.pushNamed(context, '/add-transaction');
                break;
              case 3:
                Navigator.pushNamed(context, '/financial-reports');
                break;
              case 4:
                Navigator.pushNamed(context, '/settings');
                break;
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

              // Total Monthly Expenses Card
              ExpenseSummaryCardWidget(
                totalExpenses: dashboardData["totalMonthlyExpenses"],
                isVisible: _isExpenseVisible,
                onVisibilityToggle: () {
                  setState(() {
                    _isExpenseVisible = !_isExpenseVisible;
                  });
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

              // Spending Chart
              SpendingChartWidget(),

              SizedBox(height: 3.h),

              // Full Repayment Timeframe Chart
              FullRepaymentTimeframeWidget(
                key: ValueKey('credit-cards-${creditCards.length}-${primaryCreditCard?['id'] ?? 'no-account'}'),
                accountData: primaryCreditCard,
                allCreditCards: creditCards,
              ),

              SizedBox(height: 3.h),

              // Recent Transactions
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 4.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Transactions',
                      style: AppTheme.lightTheme.textTheme.titleLarge,
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pushNamed(context, '/add-transaction');
                      },
                      child: Text('View All'),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 1.h),

              RecentTransactionsWidget(
                transactions: recentTransactions,
                onTransactionTap: (transaction) {
                  // Handle transaction tap
                },
                onTransactionLongPress: (transaction) {
                  _showTransactionContextMenu(transaction);
                },
              ),

              SizedBox(height: 2.h),

              // Quick Actions
              QuickActionsWidget(
                onAddExpense: () =>
                    Navigator.pushNamed(context, '/add-transaction'),
                onPayBill: () =>
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AccountManagement(
                          onAccountCreated: _refreshData,
                          onAccountDeleted: _refreshData,
                        ),
                      ),
                    ).then((_) {
                      // Refresh data when returning from account management
                      _refreshData();
                    }),
                onViewBudget: () =>
                    Navigator.pushNamed(context, '/financial-reports'),
              ),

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
