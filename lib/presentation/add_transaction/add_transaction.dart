/*import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/services/transaction_service.dart';
import '../../theme/app_theme.dart';
import './widgets/account_picker_widget.dart';
import './widgets/amount_input_widget.dart';
import './widgets/category_selector_widget.dart';
import './widgets/date_picker_widget.dart';
import './widgets/description_input_widget.dart';
import './widgets/merchant_input_widget.dart';
import './widgets/receipt_scanner_widget.dart';
import './widgets/transaction_options_widget.dart';

class AddTransaction extends StatefulWidget {
  const AddTransaction({Key? key}) : super(key: key);

  @override
  State<AddTransaction> createState() => _AddTransactionState();
}

class _AddTransactionState extends State<AddTransaction> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _selectedCategory = '';
  String _selectedAccount = '';
  DateTime _selectedDate = DateTime.now();
  bool _isRecurring = false;
  bool _isSplitTransaction = false;
  bool _isBusinessExpense = false;
  bool _isLoading = false;

  // Mock data for accounts
  final List<Map<String, dynamic>> _accounts = [
    {
      "id": "1",
      "name": "Navy Fed Checking",
      "balance": 2450.75,
      "type": "checking",
      "institution": "Navy Federal"
    },
    {
      "id": "2",
      "name": "USAA Savings",
      "balance": 8920.50,
      "type": "savings",
      "institution": "USAA"
    },
    {
      "id": "3",
      "name": "Chase Freedom",
      "balance": 1250.00,
      "type": "credit",
      "institution": "Chase"
    },
    {
      "id": "4",
      "name": "Discover Card",
      "balance": 850.25,
      "type": "credit",
      "institution": "Discover"
    }
  ];

  // Mock categories
  final List<Map<String, dynamic>> _categories = [
    {"id": "food", "name": "Food", "icon": "restaurant"},
    {"id": "gas", "name": "Gas", "icon": "local_gas_station"},
    {"id": "shopping", "name": "Shopping", "icon": "shopping_bag"},
    {"id": "bills", "name": "Bills", "icon": "receipt_long"},
    {"id": "entertainment", "name": "Entertainment", "icon": "movie"},
    {"id": "healthcare", "name": "Healthcare", "icon": "local_hospital"},
    {"id": "transport", "name": "Transport", "icon": "directions_car"},
    {"id": "other", "name": "Other", "icon": "category"}
  ];

  @override
  void initState() {
    super.initState();
    if (_accounts.isNotEmpty) {
      _selectedAccount = _accounts.first['id'];
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _isFormValid {
    return _amountController.text.isNotEmpty &&
        _merchantController.text.isNotEmpty &&
        _selectedCategory.isNotEmpty &&
        _selectedAccount.isNotEmpty;
  }

  void _onCategorySelected(String categoryId) {
    setState(() {
      _selectedCategory = categoryId;
    });
  }

  void _onAccountSelected(String accountId) {
    setState(() {
      _selectedAccount = accountId;
    });
  }

  void _onDateSelected(DateTime date) {
    setState(() {
      _selectedDate = date;
    });
  }

  void _onReceiptScanned(Map<String, dynamic> scannedData) {
    setState(() {
      if (scannedData['amount'] != null) {
        _amountController.text = scannedData['amount'].toString();
      }
      if (scannedData['merchant'] != null) {
        _merchantController.text = scannedData['merchant'];
      }
    });
  }

  Future<void> _saveTransaction() async {
    if (!_isFormValid) return;

    setState(() {
      _isLoading = true;
    });

    try {
      // Create transaction data object
      final transactionData = {
        'amount': double.tryParse(_amountController.text) ?? 0.0,
        'category': _selectedCategory,
        'account': _selectedAccount,
        'date': _selectedDate.toIso8601String(),
        'description': _descriptionController.text.trim(),
        'merchant': _merchantController.text.trim(),
        'type': _selectedType, // expense, income, transfer
        'tags': _selectedTags,
        'recurring': _isRecurring,
        'receiptImagePath': _receiptImagePath,
      };

      // Save transaction using Firebase service
      final success = await TransactionService.saveTransaction(transactionData);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (success) {
          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Transaction saved successfully!'),
              backgroundColor: AppTheme.getSuccessColor(),
              duration: const Duration(seconds: 2),
            ),
          );

          // Navigate back to dashboard
          Navigator.pushReplacementNamed(context, '/dashboard');
        } else {
          // Show error message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to save transaction. Please try again.'),
              backgroundColor: AppTheme.getErrorColor(),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving transaction: ${e.toString()}'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _cancelTransaction() {
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.lightTheme.appBarTheme.backgroundColor,
        foregroundColor: AppTheme.lightTheme.appBarTheme.foregroundColor,
        elevation: AppTheme.lightTheme.appBarTheme.elevation,
        leading: TextButton(
          onPressed: _cancelTransaction,
          child: Text(
            '<-',
            style: TextStyle(
              color: AppTheme.lightTheme.appBarTheme.foregroundColor,
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        title: Text(
          'Add Transaction',
          style: AppTheme.lightTheme.appBarTheme.titleTextStyle,
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _isFormValid && !_isLoading ? _saveTransaction : null,
            child: _isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.lightTheme.appBarTheme.foregroundColor!,
                      ),
                    ),
                  )
                : Text(
                    'Save',
                    style: TextStyle(
                      color: _isFormValid
                          ? AppTheme.lightTheme.appBarTheme.foregroundColor
                          : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          SizedBox(width: 4.w),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(4.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Amount Input
                AmountInputWidget(
                  controller: _amountController,
                  onChanged: (value) => setState(() {}),
                ),

                SizedBox(height: 3.h),

                // Merchant Input
                MerchantInputWidget(
                  controller: _merchantController,
                  onChanged: (value) => setState(() {}),
                ),

                SizedBox(height: 3.h),

                // Category Selector
                CategorySelectorWidget(
                  categories: _categories,
                  selectedCategory: _selectedCategory,
                  onCategorySelected: _onCategorySelected,
                ),

                SizedBox(height: 3.h),

                // Account Picker
                AccountPickerWidget(
                  accounts: _accounts,
                  selectedAccount: _selectedAccount,
                  onAccountSelected: _onAccountSelected,
                ),

                SizedBox(height: 3.h),

                // Date Picker
                DatePickerWidget(
                  selectedDate: _selectedDate,
                  onDateSelected: _onDateSelected,
                ),

                SizedBox(height: 3.h),

                // Description Input
                DescriptionInputWidget(
                  controller: _descriptionController,
                ),

                SizedBox(height: 3.h),

                // Receipt Scanner
                ReceiptScannerWidget(
                  onReceiptScanned: _onReceiptScanned,
                ),

                SizedBox(height: 3.h),

                // Transaction Options
                TransactionOptionsWidget(
                  isRecurring: _isRecurring,
                  isSplitTransaction: _isSplitTransaction,
                  isBusinessExpense: _isBusinessExpense,
                  onRecurringChanged: (value) =>
                      setState(() => _isRecurring = value),
                  onSplitChanged: (value) =>
                      setState(() => _isSplitTransaction = value),
                  onBusinessChanged: (value) =>
                      setState(() => _isBusinessExpense = value),
                ),

                SizedBox(height: 4.h),

                // Save Button
                SizedBox(
                  width: double.infinity,
                  height: 6.h,
                  child: ElevatedButton(
                    onPressed:
                        _isFormValid && !_isLoading ? _saveTransaction : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isFormValid
                          ? AppTheme.lightTheme.colorScheme.primary
                          : AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      foregroundColor:
                          AppTheme.lightTheme.colorScheme.onPrimary,
                      elevation: _isFormValid ? 2 : 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppTheme.lightTheme.colorScheme.onPrimary,
                                  ),
                                ),
                              ),
                              SizedBox(width: 2.w),
                              Text(
                                'Saving...',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            'Save Transaction',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),

                SizedBox(height: 2.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
*/
