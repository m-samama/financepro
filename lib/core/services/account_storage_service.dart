import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'user_rewards_service.dart';

class AccountStorageService {
  static const String _accountsKey = 'user_accounts';
  static const String _lastAccountIdKey = 'last_account_id';
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  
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

  /// Save a new account to local storage and Firebase
  static Future<void> saveAccount(Map<String, dynamic> account) async {
    try {
      // Add timestamps
      account['createdAt'] = DateTime.now().toIso8601String();
      account['updatedAt'] = DateTime.now().toIso8601String();
      
      final prefs = await SharedPreferences.getInstance();
      
      // Get existing accounts
      List<Map<String, dynamic>> accounts = await _getLocalAccounts();
      
      // Add new account
      accounts.add(account);
      
      // Save updated accounts list locally
      await prefs.setString(_accountsKey, jsonEncode(accounts));
      
      // Save last account ID for reference
      await prefs.setString(_lastAccountIdKey, account['id']);

      // Try to sync to Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('accounts')
              .doc(account['id'])
              .set({
            ...account,
            'userId': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // Log analytics event
          await _analytics.logEvent(
            name: 'account_created',
            parameters: {
              'account_type': account['type'] ?? 'unknown',
              'balance': (account['currentBalance'] as num?)?.toDouble() ?? 0.0,
            },
          );
          
          print('Account synced to Firebase successfully');
          
          // Update profile completion achievement since user added an account
          try {
            await UserRewardsService.updateProfileCompletion();
          } catch (e) {
            print('Could not update profile completion achievement: $e');
          }
        }
      } catch (e) {
        print('Firebase sync failed, saved locally: $e');
      }
    } catch (e) {
      print('Account save error: $e');
      rethrow;
    }
  }

  /// Get all saved accounts (local + Firebase sync)
  static Future<List<Map<String, dynamic>>> getAccounts() async {
    try {
      // First get local accounts
      List<Map<String, dynamic>> localAccounts = await _getLocalAccounts();

      // Try to sync from Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          final snapshot = await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('accounts')
              .orderBy('createdAt', descending: true)
              .get();

          if (snapshot.docs.isNotEmpty) {
            final firebaseAccounts = snapshot.docs.map((doc) {
              final data = doc.data();
              return {
                'id': doc.id,
                ...data,
                'createdAt': (data['createdAt'] as Timestamp?)?.toDate().toIso8601String() ?? 
                             DateTime.now().toIso8601String(),
                'updatedAt': (data['updatedAt'] as Timestamp?)?.toDate().toIso8601String() ?? 
                             DateTime.now().toIso8601String(),
              };
            }).toList();

            // Update local storage with Firebase data
            await _saveAllAccountsLocally(firebaseAccounts);
            return firebaseAccounts;
          }
        }
      } catch (e) {
        print('Firebase fetch failed, using local data: $e');
      }

      return localAccounts;
    } catch (e) {
      print('Error getting accounts: $e');
      return [];
    }
  }

  /// Update an existing account
  static Future<void> updateAccount(Map<String, dynamic> updatedAccount) async {
    try {
      updatedAccount['updatedAt'] = DateTime.now().toIso8601String();
      
      final prefs = await SharedPreferences.getInstance();
      List<Map<String, dynamic>> accounts = await _getLocalAccounts();
    
      // Find and update the account
      final index = accounts.indexWhere((account) => account['id'] == updatedAccount['id']);
      if (index != -1) {
        accounts[index] = updatedAccount;
        await prefs.setString(_accountsKey, jsonEncode(accounts));

        // Try to sync to Firebase
        try {
          final user = _auth.currentUser;
          if (user != null) {
            await _firestore
                .collection('users')
                .doc(user.uid)
                .collection('accounts')
                .doc(updatedAccount['id'])
                .update({
              ...updatedAccount,
              'updatedAt': FieldValue.serverTimestamp(),
            });

            // Log analytics event
            await _analytics.logEvent(
              name: 'account_updated',
              parameters: {
                'account_type': updatedAccount['type'] ?? 'unknown',
              },
            );
          }
        } catch (e) {
          print('Firebase update failed, updated locally: $e');
        }
      }
    } catch (e) {
      print('Account update error: $e');
      rethrow;
    }
  }

  /// Delete an account
  static Future<void> deleteAccount(String accountId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<Map<String, dynamic>> accounts = await _getLocalAccounts();
      
      accounts.removeWhere((account) => account['id'] == accountId);
      await prefs.setString(_accountsKey, jsonEncode(accounts));

      // Try to delete from Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('accounts')
              .doc(accountId)
              .delete();

          // Log analytics event
          await _analytics.logEvent(name: 'account_deleted');
        }
      } catch (e) {
        print('Firebase delete failed, deleted locally: $e');
      }
    } catch (e) {
      print('Account delete error: $e');
      rethrow;
    }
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

  /// Sync all pending accounts to Firebase
  static Future<void> syncToFirebase() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final localAccounts = await _getLocalAccounts();
      final batch = _firestore.batch();

      for (final account in localAccounts) {
        final docRef = _firestore
            .collection('users')
            .doc(user.uid)
            .collection('accounts')
            .doc(account['id']);

        batch.set(docRef, {
          ...account,
          'userId': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      print('All accounts synced to Firebase');
    } catch (e) {
      print('Sync to Firebase failed: $e');
    }
  }

  // Private helper methods for local storage

  static Future<List<Map<String, dynamic>>> _getLocalAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final accountsJson = prefs.getString(_accountsKey);
    
    if (accountsJson == null || accountsJson.isEmpty) {
      return [];
    }
    
    try {
      final List<dynamic> accountsList = jsonDecode(accountsJson);
      return accountsList.cast<Map<String, dynamic>>();
    } catch (e) {
      print('Error parsing local accounts: $e');
      return [];
    }
  }

  static Future<void> _saveAllAccountsLocally(List<Map<String, dynamic>> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accountsKey, jsonEncode(accounts));
  }
} 