import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AccountStorageService {
  static const String _accountsKey = 'user_accounts';
  static const String _lastAccountIdKey = 'last_account_id';
  
  // Simple event notification system
  static final List<Function()> _accountsClearedCallbacks = [];
  
  // Add a callback to be notified when accounts are cleared
  static void addAccountsClearedCallback(Function() callback) {
    _accountsClearedCallbacks.add(callback);
  }
  
  // Remove a callback
  static void removeAccountsClearedCallback(Function() callback) {
    _accountsClearedCallbacks.remove(callback);
  }
  
  // Notify all callbacks that accounts have been cleared
  static void _notifyAccountsCleared() {
    for (final callback in _accountsClearedCallbacks) {
      try {
        callback();
      } catch (e) {
        print('Error in accounts cleared callback: $e');
      }
    }
  }

  /// Save a new account to local storage
  static Future<void> saveAccount(Map<String, dynamic> account) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Get existing accounts
    List<Map<String, dynamic>> accounts = await getAccounts();
    
    // Add new account
    accounts.add(account);
    
    // Save updated accounts list
    await prefs.setString(_accountsKey, jsonEncode(accounts));
    
    // Save last account ID for reference
    await prefs.setString(_lastAccountIdKey, account['id']);
  }

  /// Get all saved accounts
  static Future<List<Map<String, dynamic>>> getAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final accountsJson = prefs.getString(_accountsKey);
    
    if (accountsJson == null || accountsJson.isEmpty) {
      return [];
    }
    
    try {
      final List<dynamic> accountsList = jsonDecode(accountsJson);
      return accountsList.cast<Map<String, dynamic>>();
    } catch (e) {
      print('Error parsing accounts: $e');
      return [];
    }
  }

  /// Update an existing account
  static Future<void> updateAccount(Map<String, dynamic> updatedAccount) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> accounts = await getAccounts();
    
    // Find and update the account
    final index = accounts.indexWhere((account) => account['id'] == updatedAccount['id']);
    if (index != -1) {
      accounts[index] = updatedAccount;
      await prefs.setString(_accountsKey, jsonEncode(accounts));
    }
  }

  /// Delete an account
  static Future<void> deleteAccount(String accountId) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> accounts = await getAccounts();
    
    accounts.removeWhere((account) => account['id'] == accountId);
    await prefs.setString(_accountsKey, jsonEncode(accounts));
  }

  /// Get a specific account by ID
  static Future<Map<String, dynamic>?> getAccount(String accountId) async {
    final accounts = await getAccounts();
    try {
      return accounts.firstWhere((account) => account['id'] == accountId);
    } catch (e) {
      return null;
    }
  }

  /// Get the last added account
  static Future<Map<String, dynamic>?> getLastAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final lastAccountId = prefs.getString(_lastAccountIdKey);
    
    if (lastAccountId != null) {
      return await getAccount(lastAccountId);
    }
    return null;
  }

  /// Get accounts by type (Credit Card, Loan, Bank Account)
  static Future<List<Map<String, dynamic>>> getAccountsByType(String type) async {
    final accounts = await getAccounts();
    return accounts.where((account) => account['type'] == type).toList();
  }

  /// Clear all saved accounts
  static Future<void> clearAllAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountsKey);
    await prefs.remove(_lastAccountIdKey);
    
    // Notify all callbacks that accounts have been cleared
    _notifyAccountsCleared();
  }

  /// Get total balance across all accounts
  static Future<double> getTotalBalance() async {
    final accounts = await getAccounts();
    double total = 0.0;
    for (final account in accounts) {
      final balance = (account['currentBalance'] as num?)?.toDouble() ?? 0.0;
      total += balance;
    }
    return total;
  }

  /// Get total debt (credit cards and loans)
  static Future<double> getTotalDebt() async {
    final accounts = await getAccounts();
    double total = 0.0;
    for (final account in accounts) {
      final type = account['type'] as String?;
      if (type == 'Credit Card' || type == 'Loan') {
        final balance = (account['currentBalance'] as num?)?.toDouble() ?? 0.0;
        total += balance;
      }
    }
    return total;
  }

  /// Get accounts with overdue payments
  static Future<List<Map<String, dynamic>>> getOverdueAccounts() async {
    final accounts = await getAccounts();
    return accounts.where((account) {
      final isOverdue = account['isOverdue'] as bool? ?? false;
      return isOverdue;
    }).toList();
  }

  /// Save account form data temporarily (for when user is filling out form)
  static Future<void> saveFormData(Map<String, dynamic> formData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('temp_account_form', jsonEncode(formData));
  }

  /// Get temporary form data
  static Future<Map<String, dynamic>?> getFormData() async {
    final prefs = await SharedPreferences.getInstance();
    final formDataJson = prefs.getString('temp_account_form');
    
    if (formDataJson == null || formDataJson.isEmpty) {
      return null;
    }
    
    try {
      return Map<String, dynamic>.from(jsonDecode(formDataJson));
    } catch (e) {
      print('Error parsing form data: $e');
      return null;
    }
  }

  /// Clear temporary form data
  static Future<void> clearFormData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('temp_account_form');
  }
} 