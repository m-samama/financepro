import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import '../../core/app_export.dart';
import '../../core/services/account_storage_service.dart';

class AddAccountDetailsScreen extends StatefulWidget {
  final String accountType;
  final Function(Map<String, dynamic>)? onAccountCreated;
  final Map<String, dynamic>? existingAccount;
  final Function(Map<String, dynamic>)? onAccountUpdated;

  const AddAccountDetailsScreen({
    Key? key,
    required this.accountType,
    this.onAccountCreated,
    this.existingAccount,
    this.onAccountUpdated,
  }) : super(key: key);

  @override
  State<AddAccountDetailsScreen> createState() =>
      _AddAccountDetailsScreenState();
}

class _AddAccountDetailsScreenState extends State<AddAccountDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final bool _isEditing;

  final TextEditingController _institutionNameController = TextEditingController();
  final TextEditingController _accountNameController = TextEditingController();
  final TextEditingController _accountNumberController = TextEditingController();
  final TextEditingController _balanceController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _interestRateController = TextEditingController();
  final TextEditingController _creditLimitController = TextEditingController();
  final TextEditingController _monthlyPaymentController = TextEditingController(); // Added for Loans

  @override
  void initState() {
    super.initState();
    _isEditing = widget.existingAccount != null;

    // When editing, do not load or persist temp form data to avoid cross-account contamination
    if (_isEditing) {
      _prefillForEditingIfNeeded();
    } else {
      _loadSavedFormData();
      _setupTextControllers();
    }
  }

  void _setupTextControllers() {
    _institutionNameController.addListener(_saveFormData);
    _accountNameController.addListener(_saveFormData);
    _accountNumberController.addListener(_saveFormData);
    _balanceController.addListener(_saveFormData);
    _dueDateController.addListener(_saveFormData);
    _interestRateController.addListener(_saveFormData);
    _creditLimitController.addListener(_saveFormData);
    _monthlyPaymentController.addListener(_saveFormData);
  }

  void _prefillForEditingIfNeeded() {
    final existing = widget.existingAccount;
    if (existing == null) return;

    // Prefill common fields
    _institutionNameController.text = (existing['institutionName'] ?? '').toString();
    _accountNameController.text = (existing['accountName'] ?? '').toString();
    _balanceController.text = _formatCurrencyText((existing['currentBalance'] as num? ?? 0).toDouble());

    final type = widget.accountType;
    if (type == 'Credit Card') {
      // Next due date from ISO → MM/DD/YYYY
      final iso = existing['nextPaymentDate'] as String?;
      if (iso != null && iso.isNotEmpty) {
        try {
          final dt = DateTime.parse(iso);
          final mm = dt.month.toString().padLeft(2, '0');
          final dd = dt.day.toString().padLeft(2, '0');
          final yyyy = dt.year.toString().padLeft(4, '0');
          _dueDateController.text = '$mm/$dd/$yyyy';
        } catch (_) {}
      }
      _interestRateController.text = (existing['interestRate'] ?? '').toString();
      _creditLimitController.text = _formatCurrencyText((existing['creditLimit'] as num? ?? 0).toDouble());
    } else if (type == 'Loan') {
      // Next due date from ISO → MM/DD/YYYY
      final iso = existing['nextPaymentDate'] as String?;
      if (iso != null && iso.isNotEmpty) {
        try {
          final dt = DateTime.parse(iso);
          final mm = dt.month.toString().padLeft(2, '0');
          final dd = dt.day.toString().padLeft(2, '0');
          final yyyy = dt.year.toString().padLeft(4, '0');
          _dueDateController.text = '$mm/$dd/$yyyy';
        } catch (_) {}
      }
      _monthlyPaymentController.text = _formatCurrencyText((existing['monthlyPayment'] as num? ?? 0).toDouble());
      // Interest rate optional for Loan in current UI; leave as-is if provided
      _interestRateController.text = (existing['interestRate'] ?? '').toString();
    }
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
    if (_isEditing) return; // Avoid saving temp data during edit flow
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
          widget.existingAccount == null
              ? 'Add ${widget.accountType}'
              : 'Edit ${widget.accountType}',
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

                // Current Balance
                TextFormField(
                  controller: _balanceController,
                  decoration: InputDecoration(
                    labelText: 'Current Balance',
                    hintText: '\$0.00',
                    prefixIcon: CustomIconWidget(
                      iconName: 'account_balance_wallet',
                      color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [_CurrencyFormatter()],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter balance';
                    }
                    return null;
                  },
                ),

                if (widget.accountType == 'Credit Card') ...[
                  SizedBox(height: 2.h),
                  // Due Date
                  TextFormField(
                    controller: _dueDateController,
                    decoration: InputDecoration(
                      labelText: 'Next Due Date',
                      hintText: 'MM/DD/YYYY',
                      prefixIcon: CustomIconWidget(
                        iconName: 'date_range',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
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

                  // Interest Rate
                  TextFormField(
                    controller: _interestRateController,
                    decoration: InputDecoration(
                      labelText: 'Interest Rate',
                      hintText: 'e.g. 18.99%',
                      prefixIcon: CustomIconWidget(
                        iconName: 'trending_up',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                  ),
                  SizedBox(height: 2.h),

                  // Credit Limit
                  TextFormField(
                    controller: _creditLimitController,
                    decoration: InputDecoration(
                      labelText: 'Credit Limit',
                      hintText: '\$0.00',
                      prefixIcon: CustomIconWidget(
                        iconName: 'account_balance',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [_CurrencyFormatter()],
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter credit limit';
                      }
                      final parsed = _parseCurrency(value);
                      if (parsed <= 0) {
                        return 'Enter a valid amount';
                      }
                      return null;
                    },
                  ),
                ],

                if (widget.accountType == 'Loan') ...[
                  SizedBox(height: 2.h),

                  // Due Date
                  TextFormField(
                    controller: _dueDateController,
                    decoration: InputDecoration(
                      labelText: 'Next Due Date',
                      hintText: 'MM/DD/YYYY',
                      prefixIcon: CustomIconWidget(
                        iconName: 'date_range',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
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
                      if (value == null || value.isEmpty) return 'Please enter due date';
                      return _parseMmDdYyyy(value) == null
                          ? 'Enter a valid date (MM/DD/YYYY)'
                          : null;
                    },
                  ),
                  SizedBox(height: 2.h),

                  // Monthly Payment
                  TextFormField(
                    controller: _monthlyPaymentController,
                    decoration: InputDecoration(
                      labelText: 'Monthly Payment',
                      hintText: '\$0.00',
                      prefixIcon: CustomIconWidget(
                        iconName: 'payments',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [_CurrencyFormatter()],
                  ),

                  SizedBox(height: 2.h),

                  // Interest Rate (APR)
                  TextFormField(
                    controller: _interestRateController,
                    decoration: InputDecoration(
                      labelText: 'Interest Rate',
                      hintText: 'e.g. 5.99%',
                      prefixIcon: CustomIconWidget(
                        iconName: 'trending_up',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                  ),
                ],

                SizedBox(height: 4.h),

                // Save button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        if (widget.existingAccount == null) {
                          // Add flow
                          final newAccount = _createAccountData();
                          widget.onAccountCreated?.call(newAccount);
                          AccountStorageService.clearFormData();
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${widget.accountType} added successfully'),
                              backgroundColor: AppTheme.getSuccessColor(),
                            ),
                          );
                        } else {
                          // Edit flow
                          final updated = _createAccountData(keepExistingId: true, preserveExisting: widget.existingAccount);
                          widget.onAccountUpdated?.call(updated);
                          AccountStorageService.clearFormData();
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${widget.accountType} updated successfully'),
                              backgroundColor: AppTheme.getSuccessColor(),
                            ),
                          );
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 2.h),
                      backgroundColor: AppTheme.lightTheme.colorScheme.primary,
                    ),
                    child: Text(
                      widget.existingAccount == null ? 'Add Account' : 'Save Changes',
                      style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.onPrimary,
                        fontWeight: FontWeight.w600,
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

  Map<String, dynamic> _createAccountData({bool keepExistingId = false, Map<String, dynamic>? preserveExisting}) {
    final preserveId = keepExistingId && preserveExisting != null;
    String accountId = preserveId ? (preserveExisting!['id'] as String) : _generateAccountId();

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
      "currentBalance": _parseCurrency(_balanceController.text),
      "isOverdue": preserveExisting?['isOverdue'] ?? false,
      "urgencyLevel": preserveExisting?['urgencyLevel'] ?? "normal"
    };

    if (widget.accountType == 'Credit Card') {
      double balance = _parseCurrency(_balanceController.text);
      double interestRate = double.tryParse(_interestRateController.text) ?? 18.99;
      double creditLimit = _parseCurrency(_creditLimitController.text);
      final DateTime dueDate = _parseMmDdYyyy(_dueDateController.text) ??
          DateTime.now().add(const Duration(days: 30));

      double minimumPayment =
          (balance * 0.02) + (balance * (interestRate / 100) / 12);
      minimumPayment = minimumPayment < 25.0 ? 25.0 : minimumPayment;

      accountData.addAll({
        // Allow over-limit by permitting negative available credit
        "availableCredit": (creditLimit - balance),
        "creditLimit": creditLimit,
        "nextPaymentDate": dueDate.toIso8601String(),
        "nextPaymentDateEpoch": dueDate.millisecondsSinceEpoch,
        "minimumPayment": minimumPayment,
        "interestRate": interestRate,
      });
    } else if (widget.accountType == 'Loan') {
      final nowPlus30 = DateTime.now().add(const Duration(days: 30));
      final existingNext = preserveExisting?['nextPaymentDate'] as String?;
      final parsedFormDue = _parseMmDdYyyy(_dueDateController.text);
      final DateTime dueDate = parsedFormDue ?? (existingNext != null
          ? DateTime.tryParse(existingNext) ?? nowPlus30
          : nowPlus30);
      accountData.addAll({
        "monthlyPayment": _parseCurrency(_monthlyPaymentController.text),
        "nextPaymentDate": dueDate.toIso8601String(),
        "nextPaymentDateEpoch": dueDate.millisecondsSinceEpoch,
        "interestRate": double.tryParse(_interestRateController.text) ?? (preserveExisting?['interestRate'] as num?)?.toDouble() ?? 5.0,
      });
    } else if (widget.accountType == 'Bank Account') {
      accountData.addAll({
        "accountType": "Checking",
      });
    }

    return accountData;
  }

  String _formatCurrencyText(double amount) {
    final fixed = amount.toStringAsFixed(2);
    final parts = fixed.split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    final decimals = parts.length > 1 ? '.${parts[1]}' : '';
    return '\$' + whole + decimals;
  }

  double _parseCurrency(String value) {
    // This function correctly strips '$' and ',' before parsing. No changes needed.
    return double.tryParse(value.replaceAll(RegExp(r'[^\d.]'), '')) ?? 0.0;
  }

  String _generateAccountId() {
    String prefix = widget.accountType == 'Credit Card'
        ? 'cc'
        : widget.accountType == 'Loan'
            ? 'loan'
            : 'bank';
    // Use microseconds to reduce likelihood of collisions when creating accounts rapidly
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}';
  }

  String? _getDefaultLogo(String accountType) {
    return null;
  }

  @override
  void dispose() {
    _institutionNameController.removeListener(_saveFormData);
    _accountNameController.removeListener(_saveFormData);
    _accountNumberController.removeListener(_saveFormData);
    _balanceController.removeListener(_saveFormData);
    _dueDateController.removeListener(_saveFormData);
    _interestRateController.removeListener(_saveFormData);
    _creditLimitController.removeListener(_saveFormData);
    _monthlyPaymentController.removeListener(_saveFormData);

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

class _DateSlashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final String newText = newValue.text;
    final String oldText = oldValue.text;

    if (newText.length < oldText.length) {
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

    final digits = newText.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) {
      return oldValue;
    }

    final oldDigitsLength = oldText.replaceAll(RegExp(r'[^0-9]'), '').length;
    String formatted = digits;

    if (digits.length > 4) {
      formatted =
          '${digits.substring(0, 2)}/${digits.substring(2, 4)}/${digits.substring(4)}';
    } else if (digits.length > 2) {
      formatted = '${digits.substring(0, 2)}/${digits.substring(2)}';
    }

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

// ** MODIFIED CLASS **
// This class now automatically adds a '$' prefix and comma separators for thousands.
class _CurrencyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // If the user tries to delete the '$' prefix, clear the field
    if (newValue.text == "\$") {
      return const TextEditingValue(
        text: "",
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Clean the input to get just digits and a decimal point
    String cleanText = newValue.text.replaceAll(RegExp(r'[^\d.]'), '');

    // Prevent multiple decimal points
    if (cleanText.split('.').length > 2) {
      return oldValue;
    }

    String integerPart = cleanText;
    String? decimalPart;

    if (cleanText.contains('.')) {
      final parts = cleanText.split('.');
      integerPart = parts[0];
      decimalPart = parts.length > 1 ? parts[1] : null;

      // Limit to two decimal places
      if (decimalPart != null && decimalPart.length > 2) {
        decimalPart = decimalPart.substring(0, 2);
      }
    }
    
    // Add commas for thousands separation
    final regEx = RegExp(r'\B(?=(\d{3})+(?!\d))');
    integerPart = integerPart.replaceAllMapped(regEx, (match) => ',');

    // Reconstruct the formatted text
    String formattedText;
    if (decimalPart != null) {
      formattedText = '\$$integerPart.$decimalPart';
    } else {
      formattedText = '\$$integerPart';
    }
    
    // Append a decimal point if the user just typed it
    if (newValue.text.endsWith('.') && !formattedText.endsWith('.')) {
      formattedText += '.';
    }

    // Calculate the new cursor position, accounting for added/removed commas
    int selectionIndex = newValue.selection.end + (formattedText.length - newValue.text.length);
    if (selectionIndex > formattedText.length) {
      selectionIndex = formattedText.length;
    }

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: selectionIndex),
    );
  }
}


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
    if (dt.month != month || dt.day != day || dt.year != year) return null;
    return dt;
  } catch (_) {
    return null;
  }
}