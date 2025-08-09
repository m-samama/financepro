import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import '../../core/app_export.dart';
import '../../core/services/account_storage_service.dart';

class AddAccountDetailsScreen extends StatefulWidget {
  final String accountType;
  final Function(Map<String, dynamic>) onAccountCreated;

  const AddAccountDetailsScreen({
    Key? key,
    required this.accountType,
    required this.onAccountCreated,
  }) : super(key: key);

  @override
  State<AddAccountDetailsScreen> createState() =>
      _AddAccountDetailsScreenState();
}

class _AddAccountDetailsScreenState extends State<AddAccountDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _institutionNameController =
      TextEditingController();
  final TextEditingController _accountNameController = TextEditingController();
  final TextEditingController _accountNumberController =
      TextEditingController();
  final TextEditingController _balanceController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _interestRateController =
      TextEditingController();
  final TextEditingController _creditLimitController = TextEditingController();
  final TextEditingController _monthlyPaymentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSavedFormData();
    _setupTextControllers();
  }

  void _setupTextControllers() {
    // Add listeners to save form data as user types
    _institutionNameController.addListener(_saveFormData);
    _accountNameController.addListener(_saveFormData);
    _accountNumberController.addListener(_saveFormData);
    _balanceController.addListener(_saveFormData);
    _dueDateController.addListener(_saveFormData);
    _interestRateController.addListener(_saveFormData);
    _creditLimitController.addListener(_saveFormData);
    _monthlyPaymentController.addListener(_saveFormData);
  }

  void _loadSavedFormData() async {
    final savedData = await AccountStorageService.getFormData();
    if (savedData != null && savedData['accountType'] == widget.accountType) {
      setState(() {
        _institutionNameController.text = savedData['institutionName'] ?? '';
        _accountNameController.text = savedData['accountName'] ?? '';
        _accountNumberController.text = savedData['accountNumber'] ?? '';
        _balanceController.text = savedData['balance'] ?? '';
        _dueDateController.text = savedData['dueDate'] ?? '';
        _interestRateController.text = savedData['interestRate'] ?? '';
        _creditLimitController.text = savedData['creditLimit'] ?? '';
        _monthlyPaymentController.text = savedData['monthlyPayment'] ?? '';
      });
    }
  }

  void _saveFormData() async {
    final formData = {
      'accountType': widget.accountType,
      'institutionName': _institutionNameController.text,
      'accountName': _accountNameController.text,
      'accountNumber': _accountNumberController.text,
      'balance': _balanceController.text,
      'dueDate': _dueDateController.text,
      'interestRate': _interestRateController.text,
      'creditLimit': _creditLimitController.text,
      'monthlyPayment': _monthlyPaymentController.text,
    };
    await AccountStorageService.saveFormData(formData);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.lightTheme.colorScheme.primary,
        elevation: 0,
        title: Text(
          'Add ${widget.accountType}',
          style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
            color: AppTheme.lightTheme.colorScheme.onPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(4.w),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                /*
                // Institution Name
                TextFormField(
                  controller: _institutionNameController,
                  decoration: InputDecoration(
                    labelText: 'Institution Name',
                    hintText: 'e.g. Chase Bank',
                    prefixIcon: CustomIconWidget(
                      iconName: 'account_balance',
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter institution name';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 2.h),
                */
                // Account Name
                TextFormField(
                  controller: _accountNameController,
                  decoration: InputDecoration(
                    labelText: 'Account Name',
                    hintText: 'e.g. Chase Sapphire Preferred',
                    prefixIcon: CustomIconWidget(
                      iconName: 'credit_card',
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter account name';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 2.h),
                /*
                // Account Number
                TextFormField(
                  controller: _accountNumberController,
                  decoration: InputDecoration(
                    labelText: 'Account Number',
                    hintText: 'e.g. 1234-5678-9012',
                    prefixIcon: CustomIconWidget(
                      iconName: 'credit_card',
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                SizedBox(height: 2.h),
                */
                // Balance
                TextFormField(
                  controller: _balanceController,
                  decoration: InputDecoration(
                    labelText: 'Current Balance',
                    hintText: 'e.g. 1000.00',
                    prefixIcon: CustomIconWidget(
                      iconName: 'account_balance_wallet',
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter balance';
                    }
                    return null;
                  },
                ),

                if (widget.accountType == 'Credit Card') ...[
                  SizedBox(height: 2.h),
                  TextFormField(
                    controller: _dueDateController,
                    decoration: InputDecoration(
                      labelText: 'Next Due Date',
                      hintText: 'MM/DD/YYYY',
                      prefixIcon: CustomIconWidget(
                        iconName: 'date_range',
                        color:
                            AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      _DateSlashFormatter(),
                    ],
                    validator: (value) {
                      if (value == null || value.isEmpty)
                        return 'Please enter due date';
                      return _parseMmDdYyyy(value) == null
                          ? 'Enter a valid date (MM/DD/YYYY)'
                          : null;
                    },
                  ),
                  SizedBox(height: 2.h),
                  TextFormField(
                    controller: _interestRateController,
                    decoration: InputDecoration(
                      labelText: 'Interest Rate',
                      hintText: 'e.g. 18.99%',
                      prefixIcon: CustomIconWidget(
                        iconName: 'trending_up',
                        color:
                            AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType:
                        TextInputType.numberWithOptions(decimal: true),
                  ),
                  SizedBox(height: 2.h),
                  TextFormField(
                    controller: _creditLimitController,
                    decoration: InputDecoration(
                      labelText: 'Credit Limit',
                      hintText: 'e.g. 10000',
                      prefixIcon: CustomIconWidget(
                        iconName: 'account_balance',
                        color:
                            AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter credit limit';
                      }
                      final parsed = double.tryParse(value);
                      if (parsed == null || parsed <= 0) {
                        return 'Enter a valid amount';
                      }
                      return null;
                    },
                  ),
                ] else if (widget.accountType == 'Loan') ...[
                  SizedBox(height: 2.h),
                  TextFormField(
                    controller: _dueDateController,
                    decoration: InputDecoration(
                      labelText: 'Next Due Date',
                      hintText: 'MM/DD/YYYY',
                      prefixIcon: CustomIconWidget(
                        iconName: 'date_range',
                        color:
                            AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      _DateSlashFormatter(),
                    ],
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter due date';
                      }
                      return _parseMmDdYyyy(value) == null
                          ? 'Enter a valid date (MM/DD/YYYY)'
                          : null;
                    },
                  ),
                  SizedBox(height: 2.h),
                  TextFormField(
                    controller: _interestRateController,
                    decoration: InputDecoration(
                      labelText: 'Interest Rate (APR)',
                      hintText: 'e.g. 5.99',
                      prefixIcon: CustomIconWidget(
                        iconName: 'trending_up',
                        color:
                            AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (value) {
                      if (value == null || value.isEmpty) return null; // optional
                      final parsed = double.tryParse(value);
                      if (parsed == null || parsed < 0) {
                        return 'Enter a valid rate';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 2.h),
                  TextFormField(
                    controller: _monthlyPaymentController,
                    decoration: InputDecoration(
                      labelText: 'Monthly Payment Amount',
                      hintText: 'e.g. 250.00',
                      prefixIcon: CustomIconWidget(
                        iconName: 'payments',
                        color:
                            AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter monthly payment amount';
                      }
                      final parsed = double.tryParse(value);
                      if (parsed == null || parsed < 0) {
                        return 'Enter a valid amount';
                      }
                      return null;
                    },
                  ),
                ],

                SizedBox(height: 4.h),

                // Save button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        // Create account data based on type
                        Map<String, dynamic> newAccount =
                            _createAccountData();

                        // Pass the new account back to the parent
                        widget.onAccountCreated(newAccount);

                        // Clear saved form data since account was successfully created
                        AccountStorageService.clearFormData();

                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                '${widget.accountType} added successfully'),
                            backgroundColor: AppTheme.getSuccessColor(),
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 2.h),
                      backgroundColor:
                          AppTheme.lightTheme.colorScheme.primary,
                    ),
                    child: Text(
                      'Add Account',
                      style: AppTheme.lightTheme.textTheme.titleMedium
                          ?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _createAccountData() {
    // Generate a unique ID based on account type and timestamp
    String accountId = _generateAccountId();

    Map<String, dynamic> accountData = {
      "id": accountId,
      "type": widget.accountType,
      "institutionName": _institutionNameController.text,
      "institutionLogo": _getDefaultLogo(widget.accountType),
      "accountName": _accountNameController.text.isNotEmpty
          ? _accountNameController.text
          : _institutionNameController.text,
      "accountNumber": _accountNumberController.text.isNotEmpty
          ? "****${_accountNumberController.text.substring(_accountNumberController.text.length - 4)}"
          : "****0000",
      "currentBalance": double.tryParse(_balanceController.text) ?? 0.0,
      "isOverdue": false,
      "urgencyLevel": "normal"
    };

    // Add type-specific fields
    if (widget.accountType == 'Credit Card') {
      double balance = double.tryParse(_balanceController.text) ?? 0.0;
      double interestRate =
          double.tryParse(_interestRateController.text) ?? 18.99;
      double creditLimit =
          double.tryParse(_creditLimitController.text) ?? 10000.0;
      final DateTime dueDate = _parseMmDdYyyy(_dueDateController.text) ??
          DateTime.now().add(const Duration(days: 30));

      // Calculate minimum payment (typically 1-3% of balance + interest)
      double minimumPayment =
          (balance * 0.02) + (balance * (interestRate / 100) / 12);
      minimumPayment =
          minimumPayment < 25.0 ? 25.0 : minimumPayment; // Minimum $25

      accountData.addAll({
        "availableCredit": (creditLimit - balance).clamp(0, creditLimit),
        "creditLimit": creditLimit,
        // Store as serializable fields; DateTime is held in local variable for app logic
        "nextPaymentDate": dueDate.toIso8601String(),
        "nextPaymentDateEpoch": dueDate.millisecondsSinceEpoch,
        "minimumPayment": minimumPayment,
        "interestRate": interestRate, // Add APR for credit cards
      });
    } else if (widget.accountType == 'Loan') {
      final DateTime dueDate =
          _parseMmDdYyyy(_dueDateController.text) ?? DateTime.now();
      accountData.addAll({
        "monthlyPayment":
            (double.tryParse(_monthlyPaymentController.text) ?? 0.0),
        "nextPaymentDate": dueDate.toIso8601String(),
        "nextPaymentDateEpoch": dueDate.millisecondsSinceEpoch,
        "interestRate": double.tryParse(_interestRateController.text) ?? 5.0,
      });
    } else if (widget.accountType == 'Bank Account') {
      accountData.addAll({
        "accountType": "Checking",
      });
    }

    return accountData;
  }

  String _generateAccountId() {
    String prefix = widget.accountType == 'Credit Card'
        ? 'cc'
        : widget.accountType == 'Loan'
            ? 'loan'
            : 'bank';
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
  }

  String? _getDefaultLogo(String accountType) {
    // Return null for now to avoid broken image URLs
    return null;
  }

  @override
  void dispose() {
    // Remove listeners
    _institutionNameController.removeListener(_saveFormData);
    _accountNameController.removeListener(_saveFormData);
    _accountNumberController.removeListener(_saveFormData);
    _balanceController.removeListener(_saveFormData);
    _dueDateController.removeListener(_saveFormData);
    _interestRateController.removeListener(_saveFormData);
    _creditLimitController.removeListener(_saveFormData);
    _monthlyPaymentController.removeListener(_saveFormData);

    // Dispose controllers
    _institutionNameController.dispose();
    _accountNameController.dispose();
    _accountNumberController.dispose();
    _balanceController.dispose();
    _dueDateController.dispose();
    _interestRateController.dispose();
    _creditLimitController.dispose();
    _monthlyPaymentController.dispose();
    super.dispose();
  }
}

/// InputFormatter that auto-inserts '/' after MM and DD while typing (MM/DD/YYYY)
/// and handles backspacing correctly.
class _DateSlashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final String newText = newValue.text;
    final String oldText = oldValue.text;

    // If the user is deleting text
    if (newText.length < oldText.length) {
      // If the character being deleted was a '/', also delete the preceding digit.
      if (oldText.endsWith('/') &&
          oldText.substring(0, oldText.length - 1) == newText) {
        final String strippedText = newText.substring(0, newText.length - 1);
        return TextEditingValue(
          text: strippedText,
          selection: TextSelection.collapsed(offset: strippedText.length),
        );
      }
      return newValue;
    }

    // If adding text
    final digits = newText.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) {
      return oldValue; // Don't allow more than 8 digits
    }

    final oldDigitsLength = oldText.replaceAll(RegExp(r'[^0-9]'), '').length;
    String formatted = digits;

    if (digits.length > 4) {
      formatted =
          '${digits.substring(0, 2)}/${digits.substring(2, 4)}/${digits.substring(4)}';
    } else if (digits.length > 2) {
      formatted = '${digits.substring(0, 2)}/${digits.substring(2)}';
    }

    // Add slash automatically after typing 2nd or 4th digit
    if (digits.length > oldDigitsLength) {
      if (digits.length == 2 || digits.length == 4) {
        formatted += '/';
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}


/// Parse MM/DD/YYYY into a DateTime; returns null if invalid
DateTime? _parseMmDdYyyy(String? input) {
  if (input == null) return null;
  final match = RegExp(r'^(\d{2})\/(\d{2})\/(\d{4})$').firstMatch(input.trim());
  if (match == null) return null;
  final month = int.tryParse(match.group(1)!);
  final day = int.tryParse(match.group(2)!);
  final year = int.tryParse(match.group(3)!);
  if (month == null || day == null || year == null) return null;
  try {
    final dt = DateTime(year, month, day);
    // Validate that DateTime didn't overflow (e.g., 02/30/2024)
    if (dt.month != month || dt.day != day || dt.year != year) return null;
    return dt;
  } catch (_) {
    return null;
  }
}
