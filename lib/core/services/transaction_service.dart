import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

class TransactionService {
  static const String _transactionsKey = 'user_transactions';
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  /// Save a new transaction (local + Firebase)
  static Future<bool> saveTransaction(Map<String, dynamic> transaction) async {
    try {
      // Add timestamp and unique ID
      transaction['id'] = DateTime.now().millisecondsSinceEpoch.toString();
      transaction['createdAt'] = DateTime.now().toIso8601String();
      transaction['updatedAt'] = DateTime.now().toIso8601String();

      // Save locally first (for offline support)
      await _saveTransactionLocally(transaction);

      // Try to sync to Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('transactions')
              .doc(transaction['id'])
              .set({
            ...transaction,
            'userId': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // Log analytics event
          await _analytics.logEvent(
            name: 'transaction_created',
            parameters: {
              'category': transaction['category'] ?? 'unknown',
              'amount': (transaction['amount'] as num?)?.toDouble() ?? 0.0,
              'type': transaction['type'] ?? 'expense',
            },
          );
          
          print('Transaction synced to Firebase successfully');
        }
      } catch (e) {
        print('Firebase sync failed, saved locally: $e');
        // Still return true since local save succeeded
      }

      return true;
    } catch (e) {
      print('Transaction save error: $e');
      return false;
    }
  }

  /// Get all transactions (local + Firebase sync)
  static Future<List<Map<String, dynamic>>> getTransactions() async {
    try {
      // First get local transactions
      List<Map<String, dynamic>> localTransactions = await _getLocalTransactions();

      // Try to sync from Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          final snapshot = await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('transactions')
              .orderBy('createdAt', descending: true)
              .get();

          if (snapshot.docs.isNotEmpty) {
            final firebaseTransactions = snapshot.docs.map((doc) {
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
            await _saveAllTransactionsLocally(firebaseTransactions);
            return firebaseTransactions;
          }
        }
      } catch (e) {
        print('Firebase fetch failed, using local data: $e');
      }

      return localTransactions;
    } catch (e) {
      print('Error getting transactions: $e');
      return [];
    }
  }

  /// Update an existing transaction
  static Future<bool> updateTransaction(Map<String, dynamic> updatedTransaction) async {
    try {
      updatedTransaction['updatedAt'] = DateTime.now().toIso8601String();

      // Update locally
      await _updateTransactionLocally(updatedTransaction);

      // Try to sync to Firebase
      try {
        final user = _auth.currentUser;
        if (user != null && updatedTransaction['id'] != null) {
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('transactions')
              .doc(updatedTransaction['id'])
              .update({
            ...updatedTransaction,
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // Log analytics event
          await _analytics.logEvent(
            name: 'transaction_updated',
            parameters: {
              'category': updatedTransaction['category'] ?? 'unknown',
              'amount': (updatedTransaction['amount'] as num?)?.toDouble() ?? 0.0,
            },
          );
        }
      } catch (e) {
        print('Firebase update failed, updated locally: $e');
      }

      return true;
    } catch (e) {
      print('Transaction update error: $e');
      return false;
    }
  }

  /// Delete a transaction
  static Future<bool> deleteTransaction(String transactionId) async {
    try {
      // Delete locally
      await _deleteTransactionLocally(transactionId);

      // Try to delete from Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('transactions')
              .doc(transactionId)
              .delete();

          // Log analytics event
          await _analytics.logEvent(name: 'transaction_deleted');
        }
      } catch (e) {
        print('Firebase delete failed, deleted locally: $e');
      }

      return true;
    } catch (e) {
      print('Transaction delete error: $e');
      return false;
    }
  }

  /// Get transactions by category
  static Future<List<Map<String, dynamic>>> getTransactionsByCategory(String category) async {
    final allTransactions = await getTransactions();
    return allTransactions.where((t) => t['category'] == category).toList();
  }

  /// Get transactions by date range
  static Future<List<Map<String, dynamic>>> getTransactionsByDateRange(
    DateTime startDate, 
    DateTime endDate
  ) async {
    final allTransactions = await getTransactions();
    return allTransactions.where((t) {
      try {
        final transactionDate = DateTime.parse(t['createdAt'] ?? '');
        return transactionDate.isAfter(startDate) && transactionDate.isBefore(endDate);
      } catch (e) {
        return false;
      }
    }).toList();
  }

  /// Sync all pending transactions to Firebase
  static Future<void> syncToFirebase() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final localTransactions = await _getLocalTransactions();
      final batch = _firestore.batch();

      for (final transaction in localTransactions) {
        final docRef = _firestore
            .collection('users')
            .doc(user.uid)
            .collection('transactions')
            .doc(transaction['id']);

        batch.set(docRef, {
          ...transaction,
          'userId': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      print('All transactions synced to Firebase');
    } catch (e) {
      print('Sync to Firebase failed: $e');
    }
  }

  /// Clear all transactions (emergency cleanup)
  static Future<void> clearAllTransactions() async {
    try {
      // Clear local storage
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_transactionsKey);

      // Clear from Firebase
      try {
        final user = _auth.currentUser;
        if (user != null) {
          final snapshot = await _firestore
              .collection('users')
              .doc(user.uid)
              .collection('transactions')
              .get();

          final batch = _firestore.batch();
          for (final doc in snapshot.docs) {
            batch.delete(doc.reference);
          }
          await batch.commit();
        }
      } catch (e) {
        print('Firebase clear failed: $e');
      }
    } catch (e) {
      print('Clear transactions error: $e');
    }
  }

  // Private helper methods for local storage

  static Future<void> _saveTransactionLocally(Map<String, dynamic> transaction) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> transactions = await _getLocalTransactions();
    transactions.add(transaction);
    await prefs.setString(_transactionsKey, jsonEncode(transactions));
  }

  static Future<List<Map<String, dynamic>>> _getLocalTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final transactionsJson = prefs.getString(_transactionsKey);
    
    if (transactionsJson == null || transactionsJson.isEmpty) {
      return [];
    }
    
    try {
      final List<dynamic> transactionsList = jsonDecode(transactionsJson);
      return transactionsList.cast<Map<String, dynamic>>();
    } catch (e) {
      print('Error parsing local transactions: $e');
      return [];
    }
  }

  static Future<void> _updateTransactionLocally(Map<String, dynamic> updatedTransaction) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> transactions = await _getLocalTransactions();
    
    final index = transactions.indexWhere((t) => t['id'] == updatedTransaction['id']);
    if (index != -1) {
      transactions[index] = updatedTransaction;
      await prefs.setString(_transactionsKey, jsonEncode(transactions));
    }
  }

  static Future<void> _deleteTransactionLocally(String transactionId) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> transactions = await _getLocalTransactions();
    
    transactions.removeWhere((t) => t['id'] == transactionId);
    await prefs.setString(_transactionsKey, jsonEncode(transactions));
  }

  static Future<void> _saveAllTransactionsLocally(List<Map<String, dynamic>> transactions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_transactionsKey, jsonEncode(transactions));
  }
}
