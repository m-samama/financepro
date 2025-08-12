import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/services/account_storage_service.dart';
import './widgets/account_card_widget.dart';
import './widgets/add_account_bottom_sheet.dart';
import './widgets/filter_chip_widget.dart';
import './add_account_details_screen.dart';
import './sorting_utils.dart';

class AccountManagement extends StatefulWidget {
  final VoidCallback? onAccountCreated;
  final VoidCallback? onAccountDeleted;

  const AccountManagement({
    Key? key,
    this.onAccountCreated,
    this.onAccountDeleted,
  }) : super(key: key);

  @override
  State<AccountManagement> createState() => _AccountManagementState();
}

class _AccountManagementState extends State<AccountManagement> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _selectedFilter = 'All';
  String _sortOption = 'None';
  bool _isLoading = false;

  final List<String> _filterOptions = [
    'All',
    'Credit Cards',
    'Loans',
    'Bank Accounts',
    'Overdue Payments'
  ];

  // Map from filter label -> stored type value
  final Map<String, String?> _filterMapping = {
    'All': null,
    'Credit Cards': 'Credit Card',
    'Loans': 'Loan',
    'Bank Accounts': 'Bank Account',
    'Overdue Payments': null, // special case handled separately
  };

  // Accounts list - will be loaded from storage
  List<Map<String, dynamic>> _accounts = [];

  List<Map<String, dynamic>> get _filteredAccounts {
    List<Map<String, dynamic>> filtered = _accounts;

    // Apply search filter
    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase().trim();
      filtered = filtered.where((account) {
        final accountName =
            (account["accountName"] ?? '').toString().toLowerCase();
        final institutionName =
            (account["institutionName"] ?? '').toString().toLowerCase();
        return accountName.contains(searchTerm) ||
            institutionName.contains(searchTerm);
      }).toList();
    }

    // Apply category filter
    if (_selectedFilter != 'All') {
      if (_selectedFilter == 'Overdue Payments') {
        filtered = filtered.where(_isAccountOverdue).toList();
      } else {
        final mappedType = _filterMapping[_selectedFilter];
        filtered = filtered.where((account) {
          final type = (account["type"] ?? '').toString().toLowerCase().trim();
          return type == (mappedType ?? '').toLowerCase().trim();
        }).toList();
      }
    }

    // Apply sorting (delegated to utils)
    filtered = SortingUtils.applySorting(filtered, _sortOption);

    return filtered;
  }

  bool _isAccountOverdue(Map<String, dynamic> account) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    // Prefer explicit epoch if available
    final epoch = account['nextPaymentDateEpoch'];
    if (epoch is int) {
      return epoch < nowMs;
    }
    if (epoch is num) {
      return epoch.toInt() < nowMs;
    }

    // Fallback to ISO date string
    final iso = account['nextPaymentDate'];
    if (iso is String && iso.isNotEmpty) {
      try {
        final dt = DateTime.parse(iso);
        return dt.isBefore(DateTime.now());
      } catch (_) {}
    }

    // Finally, use stored flag if present
    final overdueVal = account['isOverdue'];
    if (overdueVal is bool) return overdueVal;
    if (overdueVal is String) return overdueVal.toLowerCase().trim() == 'true';
    if (overdueVal is num) return overdueVal != 0;
    return false;
  }

  // balance helper moved to SortingUtils

  Map<String, List<Map<String, dynamic>>> get _groupedAccounts {
    final filtered = _filteredAccounts;
    final Map<String, List<Map<String, dynamic>>> grouped = {};

    for (final account in filtered) {
      final type = account["type"]?.toString() ?? 'Other';
      if (!grouped.containsKey(type)) {
        grouped[type] = [];
      }
      grouped[type]!.add(account);
    }

    return grouped;
  }

  List<String> _getOrderedGroupKeys(Map<String, List<Map<String, dynamic>>> grouped) {
    final keys = grouped.keys.toList();
    if (_selectedFilter == 'All' && _sortOption == 'None') {
      int prio(String type) {
        switch (type) {
          case 'Credit Card':
            return 0;
          case 'Loan':
            return 1;
          case 'Bank Account':
            return 2;
          default:
            return 3;
        }
      }
      keys.sort((a, b) => prio(a).compareTo(prio(b)));
    }
    return keys;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    
    // Note: No listeners to remove
    
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadAccountsFromStorage();
    
    // Note: Account clearing events are handled by navigation refresh
  }

  Future<void> _refreshAccounts() async {
    setState(() {
      _isLoading = true;
    });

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

  void _loadAccountsFromStorage() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final accounts = await AccountStorageService.getAccounts();
      setState(() {
        _accounts = accounts;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading accounts: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Note: Account clearing is now handled by navigation refresh

  // Update sort option and trigger rebuild
  void _updateSortOption(String newSortOption) {
    setState(() {
      _sortOption = newSortOption;
    });
  }

  void _showAddAccountBottomSheet() {
    HapticFeedback.lightImpact();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddAccountBottomSheet(
        onAccountTypeSelected: (type) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Selected: $type'),
              duration: const Duration(milliseconds: 500),
            ),
          );

          // Clear draft form data fully before navigating (avoid race)
          AccountStorageService.clearFormData().then((_) {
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
          });
        },
      ),
    );
  }

  void _handleNewAccountCreated(Map<String, dynamic> newAccount) async {
    try {
      await AccountStorageService.saveAccount(newAccount);
      setState(() {
        _accounts.add(newAccount);
      });
      widget.onAccountCreated?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${newAccount["accountName"]} added successfully!'),
          backgroundColor: AppTheme.getSuccessColor(),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      print('Error saving account: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Error saving account. Please try again.'),
          backgroundColor: AppTheme.getErrorColor(),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _handleAccountTap(Map<String, dynamic> account) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddAccountDetailsScreen(
          accountType: account['type'] as String,
          existingAccount: Map<String, dynamic>.from(account), // pass a copy to avoid side-effects
          onAccountUpdated: (updated) async {
            await AccountStorageService.updateAccount(updated);
            setState(() {
              final idx = _accounts.indexWhere((a) => a['id'] == updated['id']);
              if (idx != -1) _accounts[idx] = updated;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${updated["accountName"]} updated'),
                duration: const Duration(seconds: 2),
              ),
            );
          },
        ),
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
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AddAccountDetailsScreen(
              accountType: account['type'] as String,
              existingAccount: Map<String, dynamic>.from(account), // pass a copy to avoid side-effects
              onAccountUpdated: (updated) async {
                await AccountStorageService.updateAccount(updated);
                setState(() {
                  final idx = _accounts.indexWhere((a) => a['id'] == updated['id']);
                  if (idx != -1) _accounts[idx] = updated;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${updated["accountName"]} updated'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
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
            onPressed: () async {
              try {
                await AccountStorageService.deleteAccount(account["id"]);
                setState(() {
                  _accounts.removeWhere((acc) => acc["id"] == account["id"]);
                });
                widget.onAccountDeleted?.call();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${account["accountName"]} deleted'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              } catch (e) {
                print('Error deleting account: $e');
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                        'Error deleting account. Please try again.'),
                    backgroundColor: AppTheme.getErrorColor(),
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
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
        backgroundColor: Color(0xFF70A1C0),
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
      body: Listener(
        onPointerDown: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _refreshAccounts,
            color: AppTheme.lightTheme.primaryColor,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.of(context).size.height - 
                             MediaQuery.of(context).padding.top - 
                             kToolbarHeight - 
                             MediaQuery.of(context).viewInsets.bottom,
                ),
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
                              onPressed: _showFilterOptionsModal,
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
                                  if (_selectedFilter == 'All') {
                                    _sortOption = 'None';
                                  }
                                });
                              },
                            ),
                          );
                        },
                      ),
                    ),

                    // Account List
                    _isLoading
                        ? Container(
                            height: 40.h,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppTheme.lightTheme.primaryColor,
                              ),
                            ),
                          )
                        : _filteredAccounts.isEmpty
                            ? _buildEmptyState()
                            : Container(
                                padding: EdgeInsets.all(4.w),
                                child: Column(
                                  children: _getOrderedGroupKeys(_groupedAccounts)
                                      .map((type) {
                                    final accounts = _groupedAccounts[type]!;
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: EdgeInsets.only(
                                              left: 2.w, bottom: 2.h, top: 2.h),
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
                                                  padding: EdgeInsets.only(
                                                      bottom: 2.h),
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
                                  }).toList(),
                                ),
                              ),
                  ],
                ),
              ),
            ),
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
          color: AppTheme
              .lightTheme.floatingActionButtonTheme.foregroundColor!,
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

// Bottom-sheet UI for filter/sort options (presentation only, no functionality yet)
extension _FilterOptionsModal on _AccountManagementState {
  void _showFilterOptionsModal() {
    final options = <Map<String, String>>[
      {'value': 'Balance ↑', 'label': 'Balance ↑ (lowest → highest)'},
      {'value': 'Balance ↓', 'label': 'Balance ↓ (highest → lowest)'},
      {'value': 'Interest ↑', 'label': 'Interest ↑ (lowest → highest)'},
      {'value': 'Interest ↓', 'label': 'Interest ↓ (highest → lowest)'},
      {'value': 'Due Soonest', 'label': 'Due Soonest (next closest due date first)'},
      {'value': 'Due Latest', 'label': 'Due Latest (farthest out due date first)'},
      {'value': 'Most Overdue', 'label': 'Most Overdue (most overdue → least overdue)'},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.lightTheme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          padding: EdgeInsets.only(
            left: 6.w,
            right: 6.w,
            top: 1.5.h,
            bottom: MediaQuery.of(context).viewInsets.bottom + 3.h,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 12.w,
                    height: 0.5.h,
                    decoration: BoxDecoration(
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                SizedBox(height: 2.5.h),
                Text(
                  'Sort & Filter',
                  style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2.h),
                ...options.map((opt) => ListTile(
                      dense: false,
                      contentPadding: EdgeInsets.zero,
                      leading: Radio<String>(
                        value: opt['value']!,
                        groupValue: _sortOption,
                        onChanged: (value) {
                          _updateSortOption(value ?? 'None');
                          Navigator.pop(context);
                        },
                        activeColor: AppTheme.lightTheme.colorScheme.primary,
                      ),
                      title: Text(
                        opt['label']!,
                        style: AppTheme.lightTheme.textTheme.bodyLarge,
                      ),
                      onTap: () {
                        _updateSortOption(opt['value']!);
                        Navigator.pop(context);
                      },
                    )),
                SizedBox(height: 1.h),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
