import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import '../../core/app_export.dart';

class AddAccountDetailsScreen extends StatefulWidget {
  final String accountType;
  final Function(Map<String, dynamic>) onAccountCreated;

  const AddAccountDetailsScreen({
    Key? key,
    required this.accountType,
    required this.onAccountCreated,
  }) : super(key: key);

  @override
  State<AddAccountDetailsScreen> createState() => _AddAccountDetailsScreenState();
}

class _AddAccountDetailsScreenState extends State<AddAccountDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _institutionNameController = TextEditingController();
  final TextEditingController _accountNameController = TextEditingController();
  final TextEditingController _accountNumberController = TextEditingController();
  final TextEditingController _balanceController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _interestRateController = TextEditingController();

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
                      labelText: 'Due Date',
                      hintText: 'e.g. 15th of each month',
                      prefixIcon: CustomIconWidget(
                        iconName: 'date_range',
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  SizedBox(height: 2.h),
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
                    keyboardType: TextInputType.number,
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
                        Map<String, dynamic> newAccount = _createAccountData();
                        
                        // Pass the new account back to the parent
                        widget.onAccountCreated(newAccount);
                        
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${widget.accountType} added successfully'),
                            backgroundColor: AppTheme.getSuccessColor(),
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 2.h),
                      backgroundColor: AppTheme.lightTheme.colorScheme.primary,
                    ),
                    child: Text(
                      'Add Account',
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
      accountData.addAll({
        "availableCredit": 10000.00 - (double.tryParse(_balanceController.text) ?? 0.0),
        "creditLimit": 10000.00,
        "nextPaymentDate": _dueDateController.text.isNotEmpty ? _dueDateController.text : "2024-01-15",
        "minimumPayment": 25.00,
      });
    } else if (widget.accountType == 'Loan') {
      accountData.addAll({
        "monthlyPayment": 250.00,
        "nextPaymentDate": "2024-01-20",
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
    String prefix = widget.accountType == 'Credit Card' ? 'cc' : 
                   widget.accountType == 'Loan' ? 'loan' : 'bank';
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
  }

  String? _getDefaultLogo(String accountType) {
    // Return null for now to avoid broken image URLs
    return null;
  }

  @override
  void dispose() {
    _institutionNameController.dispose();
    _accountNameController.dispose();
    _accountNumberController.dispose();
    _balanceController.dispose();
    _dueDateController.dispose();
    _interestRateController.dispose();
    super.dispose();
  }
}
