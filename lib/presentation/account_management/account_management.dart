import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import './widgets/account_card_widget.dart';
import './widgets/add_account_bottom_sheet.dart';
import './widgets/filter_chip_widget.dart';
import './add_account_details_screen.dart';

class AccountManagement extends StatefulWidget {
  const AccountManagement({Key? key}) : super(key: key);

  @override
  State<AccountManagement> createState() => _AccountManagementState();
}

class _AccountManagementState extends State<AccountManagement>
    with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';
  bool _isLoading = false;

  final List<String> _filterOptions = [
    'All',
    'Credit Cards',
    'Loans',
    'Bank Accounts',
    'Overdue Payments'
  ];

  // Mock data for financial accounts
  List<Map<String, dynamic>> _accounts = [
    {
      "id": "cc_001",
      "type": "Credit Card",
      "institutionName": "Chase",
      "institutionLogo": null,
      "accountName": "Chase Sapphire Preferred",
      "accountNumber": "****1234",
      "currentBalance": 2450.75,
      "availableCredit": 7549.25,
      "creditLimit": 10000.00,
      "nextPaymentDate": "2024-01-15",
      "minimumPayment": 125.50,
      "isOverdue": false,
      "urgencyLevel": "normal"
    },
    {
      "id": "cc_002",
      "type": "Credit Card",
      "institutionName": "Discover",
      "institutionLogo": null,
      "accountName": "Discover it Cash Back",
      "accountNumber": "****5678",
      "currentBalance": 892.30,
      "availableCredit": 4107.70,
      "creditLimit": 5000.00,
      "nextPaymentDate": "2024-01-12",
      "minimumPayment": 35.00,
      "isOverdue": true,
      "urgencyLevel": "high"
    },
    {
      "id": "loan_001",
      "type": "Loan",
      "institutionName": "Navy Federal",
      "institutionLogo": null,
      "accountName": "Auto Loan",
      "accountNumber": "****9012",
      "currentBalance": 18750.00,
      "monthlyPayment": 425.00,
      "nextPaymentDate": "2024-01-20",
      "interestRate": 3.25,
      "isOverdue": false,
      "urgencyLevel": "normal"
    },
    {
      "id": "loan_002",
      "type": "Loan",
      "institutionName": "USAA",
      "institutionLogo": null,
      "accountName": "Personal Loan",
      "accountNumber": "****3456",
      "currentBalance": 8250.00,
      "monthlyPayment": 275.00,
      "nextPaymentDate": "2024-01-18",
      "interestRate": 5.75,
      "isOverdue": false,
      "urgencyLevel": "normal"
    },
    {
      "id": "bank_001",
      "type": "Bank Account",
      "institutionName": "US Bank",
      "institutionLogo": null,
      "accountName": "Checking Account",
      "accountNumber": "****7890",
      "currentBalance": 3250.75,
      "accountType": "Checking",
      "isOverdue": false,
      "urgencyLevel": "normal"
    },
    {
      "id": "bank_002",
      "type": "Bank Account",
      "institutionName": "Alaska Air",
      "institutionLogo": null,
      "accountName": "Savings Account",
      "accountNumber": "****2468",
      "currentBalance": 15750.50,
      "accountType": "Savings",
      "isOverdue": false,
      "urgencyLevel": "normal"
    }
  ];

  List<Map<String, dynamic>> get _filteredAccounts {
    List<Map<String, dynamic>> filtered = _accounts;

    // Apply search filter
    if (_searchController.text.isNotEmpty) {
      filtered = filtered.where((account) {
        final searchTerm = _searchController.text.toLowerCase();
        return (account["accountName"] as String)
                .toLowerCase()
                .contains(searchTerm) ||
            (account["institutionName"] as String)
                .toLowerCase()
                .contains(searchTerm);
      }).toList();
    }

    // Apply category filter
    if (_selectedFilter != 'All') {
      if (_selectedFilter == 'Overdue Payments') {
        filtered =
            filtered.where((account) => account["isOverdue"] == true).toList();
      } else {
        filtered = filtered
            .where((account) => account["type"] == _selectedFilter)
            .toList();
      }
    }

    return filtered;
  }

  Map<String, List<Map<String, dynamic>>> get _groupedAccounts {
    final filtered = _filteredAccounts;
    final Map<String, List<Map<String, dynamic>>> grouped = {};

    for (final account in filtered) {
      final type = account["type"] as String;
      if (!grouped.containsKey(type)) {
        grouped[type] = [];
      }
      grouped[type]!.add(account);
    }

    return grouped;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshAccounts() async {
    setState(() {
      _isLoading = true;
    });

    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));

    setState(() {
      _isLoading = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account balances updated'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _showAddAccountBottomSheet() {
    // Add haptic feedback
    HapticFeedback.lightImpact();
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddAccountBottomSheet(
        onAccountTypeSelected: (type) {
          // Add visual feedback
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Selected: $type'),
              duration: const Duration(milliseconds: 500),
            ),
          );
          
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddAccountDetailsScreen(
                accountType: type,
                onAccountCreated: _handleNewAccountCreated,
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleNewAccountCreated(Map<String, dynamic> newAccount) {
    setState(() {
      _accounts.add(newAccount);
    });
    
    // Show success message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${newAccount["accountName"]} added successfully!'),
        backgroundColor: AppTheme.getSuccessColor(),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleAccountTap(Map<String, dynamic> account) {
    // Navigate to detailed account view
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Opening ${account["accountName"]}...'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleAccountAction(Map<String, dynamic> account, String action) {
    HapticFeedback.lightImpact();

    switch (action) {
      case 'payment':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Making payment for ${account["accountName"]}...'),
            duration: const Duration(seconds: 2),
          ),
        );
        break;
      case 'statements':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Viewing statements for ${account["accountName"]}...'),
            duration: const Duration(seconds: 2),
          ),
        );
        break;
      case 'edit':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Editing ${account["accountName"]}...'),
            duration: const Duration(seconds: 2),
          ),
        );
        break;
      case 'delete':
        _showDeleteConfirmation(account);
        break;
    }
  }

  void _showDeleteConfirmation(Map<String, dynamic> account) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content:
            Text('Are you sure you want to delete ${account["accountName"]}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _accounts.removeWhere((acc) => acc["id"] == account["id"]);
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${account["accountName"]} deleted'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: Text(
              'Delete',
              style: TextStyle(color: AppTheme.getErrorColor()),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Account Management',
          style: AppTheme.lightTheme.appBarTheme.titleTextStyle,
        ),
        backgroundColor: AppTheme.lightTheme.appBarTheme.backgroundColor,
        foregroundColor: AppTheme.lightTheme.appBarTheme.foregroundColor,
        elevation: AppTheme.lightTheme.appBarTheme.elevation,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: CustomIconWidget(
            iconName: 'arrow_back',
            color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
            size: 24,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _refreshAccounts,
            icon: CustomIconWidget(
              iconName: 'refresh',
              color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
              size: 24,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAccounts,
          color: AppTheme.lightTheme.primaryColor,
          child: Column(
            children: [
              // Search Bar
              Container(
                padding: EdgeInsets.all(4.w),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search accounts...',
                          prefixIcon: Padding(
                            padding: EdgeInsets.all(3.w),
                            child: CustomIconWidget(
                              iconName: 'search',
                              color: AppTheme
                                  .lightTheme.colorScheme.onSurfaceVariant,
                              size: 20,
                            ),
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: CustomIconWidget(
                                    iconName: 'clear',
                                    color: AppTheme.lightTheme.colorScheme
                                        .onSurfaceVariant,
                                    size: 20,
                                  ),
                                )
                              : null,
                        ),
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                    SizedBox(width: 3.w),
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.lightTheme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.lightTheme.colorScheme.outline,
                        ),
                      ),
                      child: IconButton(
                        onPressed: () {
                          // Show filter options
                        },
                        icon: CustomIconWidget(
                          iconName: 'filter_list',
                          color: AppTheme.lightTheme.colorScheme.primary,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Filter Chips
              Container(
                height: 6.h,
                padding: EdgeInsets.symmetric(horizontal: 4.w),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _filterOptions.length,
                  itemBuilder: (context, index) {
                    final option = _filterOptions[index];
                    return Padding(
                      padding: EdgeInsets.only(right: 2.w),
                      child: FilterChipWidget(
                        label: option,
                        isSelected: _selectedFilter == option,
                        onSelected: (selected) {
                          setState(() {
                            _selectedFilter = selected ? option : 'All';
                          });
                        },
                      ),
                    );
                  },
                ),
              ),

              // Account List
              Expanded(
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.lightTheme.primaryColor,
                        ),
                      )
                    : _filteredAccounts.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: EdgeInsets.all(4.w),
                            itemCount: _groupedAccounts.keys.length,
                            itemBuilder: (context, index) {
                              final type =
                                  _groupedAccounts.keys.elementAt(index);
                              final accounts = _groupedAccounts[type]!;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (index > 0) SizedBox(height: 3.h),
                                  Padding(
                                    padding:
                                        EdgeInsets.only(left: 2.w, bottom: 2.h),
                                    child: Text(
                                      type,
                                      style: AppTheme
                                          .lightTheme.textTheme.titleMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  ...accounts
                                      .map((account) => Padding(
                                            padding:
                                                EdgeInsets.only(bottom: 2.h),
                                            child: AccountCardWidget(
                                              account: account,
                                              onTap: () =>
                                                  _handleAccountTap(account),
                                              onAction: (action) =>
                                                  _handleAccountAction(
                                                      account, action),
                                            ),
                                          ))
                                      .toList(),
                                ],
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddAccountBottomSheet,
        backgroundColor:
            AppTheme.lightTheme.floatingActionButtonTheme.backgroundColor,
        foregroundColor:
            AppTheme.lightTheme.floatingActionButtonTheme.foregroundColor,
        child: CustomIconWidget(
          iconName: 'add',
          color: AppTheme.lightTheme.floatingActionButtonTheme.foregroundColor!,
          size: 24,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(8.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomImageWidget(
              imageUrl:
                  "https://images.unsplash.com/photo-1554224155-6726b3ff858f?fm=jpg&q=60&w=3000&ixlib=rb-4.0.3",
              width: 40.w,
              height: 25.h,
              fit: BoxFit.contain,
            ),
            SizedBox(height: 3.h),
            Text(
              'No Accounts Found',
              style: AppTheme.lightTheme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 1.h),
            Text(
              'Add your first account to start tracking your finances',
              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 4.h),
            ElevatedButton(
              onPressed: _showAddAccountBottomSheet,
              child: const Text('Add Your First Account'),
            ),
          ],
        ),
      ),
    );
  }
}
