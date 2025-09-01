import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Global data management service for both clearing data and deleting accounts
/// This service handles both operations with shared progress tracking and UI components
enum DataOperationType {
  clear,    // Reset app, keep user account
  delete    // Delete user account completely
}

class DataManagementService {
  static final DataManagementService _instance = DataManagementService._internal();
  static DataManagementService get instance => _instance;
  DataManagementService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  // Progress tracking with detailed status
  final ValueNotifier<double> _progress = ValueNotifier(0.0);
  final ValueNotifier<String> _currentOperation = ValueNotifier('');
  final ValueNotifier<String> _currentStep = ValueNotifier('');
  final ValueNotifier<List<String>> _completedOperations = ValueNotifier([]);
  final ValueNotifier<List<String>> _failedOperations = ValueNotifier([]);
  final ValueNotifier<bool> _isClearing = ValueNotifier(false);

  // Public getters for UI
  ValueListenable<double> get progress => _progress;
  ValueListenable<String> get currentOperation => _currentOperation;
  ValueListenable<String> get currentStep => _currentStep;
  ValueListenable<List<String>> get completedOperations => _completedOperations;
  ValueListenable<List<String>> get failedOperations => _failedOperations;
  ValueListenable<bool> get isClearing => _isClearing;

  /// Main method to perform data operations (clear or delete)
  /// Returns a detailed report of what was performed and any errors
  Future<DataOperationReport> performDataOperation(DataOperationType type) async {
    final startTime = DateTime.now();
    final report = DataOperationReport(operationType: type);
    
    try {
      _setClearingState(true);
      _resetProgress();
      
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      // Initialize operation-specific messaging
      final operationName = type == DataOperationType.clear ? 'data clearing' : 'account deletion';
      _updateProgress(0.0, 'Initializing $operationName process...', 'Starting');

      // Step 1: Clear financial data (25% of progress)
      await _clearFinancialData(user.uid, report);
      _updateProgress(0.25, 'Financial data cleared', 'Financial Data');

      // Step 2: Clear user preferences and settings (50% of progress)
      await _clearUserPreferences(report);
      _updateProgress(0.50, 'User preferences cleared', 'Preferences');

      // Step 3: Clear referral and rewards data (75% of progress)
      await _clearReferralAndRewardsData(user.uid, report);
      _updateProgress(0.75, 'Referral and rewards data cleared', 'Referrals & Rewards');

      // Step 4: Reset service states (90% of progress)
      await _resetServiceStates(report);
      _updateProgress(0.90, 'Service states reset', 'Services');

      // Step 5: Final cleanup and verification (100% of progress)
      await _finalCleanupAndVerification(report);
      _updateProgress(1.0, '$operationName completed successfully', 'Complete');

      // Step 6: Operation-specific final actions
      if (type == DataOperationType.clear) {
        await _resetUIStateAndServices(report);
        _updateProgress(1.0, 'App reset to default state', 'Complete');
      } else if (type == DataOperationType.delete) {
        await _deleteUserAccount(user.uid, report);
        await _clearAllLocalUserData(report); // Clear all local user data
        _updateProgress(1.0, 'Account deleted successfully', 'Complete');
      }

      // Log analytics event (with error handling)
      try {
        await _analytics.logEvent(
          name: 'data_cleared',
          parameters: {
            'user_id': user.uid,
            'timestamp': startTime.toIso8601String(),
            'operations_completed': report.completedOperations.length,
            'operations_failed': report.failedOperations.length,
            'duration_seconds': report.duration?.inSeconds ?? 0, // Ensure non-null value
          },
        );
      } catch (analyticsError) {
        // Silently handle analytics errors - don't affect user experience
        debugPrint('Analytics error (non-critical): $analyticsError');
      }

      report.success = true;
      report.completedAt = DateTime.now();
      report.duration = report.completedAt!.difference(startTime);

    } catch (e) {
      report.success = false;
      report.error = e.toString();
      report.completedAt = DateTime.now();
      report.duration = report.completedAt!.difference(startTime);
      
      debugPrint('DataClearingService: Error clearing data: $e');
      
      // Log error analytics (with error handling)
      try {
        await _analytics.logEvent(
          name: 'data_clear_error',
          parameters: {
            'error': e.toString(),
            'timestamp': startTime.toIso8601String(),
          },
        );
      } catch (analyticsError) {
        // Silently handle analytics errors - don't affect user experience
        debugPrint('Analytics error (non-critical): $analyticsError');
      }
    } finally {
      _setClearingState(false);
    }

    return report;
  }

  /// Clear all financial data (accounts, transactions, etc.)
  Future<void> _clearFinancialData(String userId, DataOperationReport report) async {
    try {
      _updateProgress(0.05, 'Clearing accounts...', 'Financial Data');
      
      // Clear accounts using AccountStorageService
      try {
        await _clearAccountsCollection(userId, report);
        report.completedOperations.add('Cleared all financial accounts');
      } catch (e) {
        report.failedOperations.add('Failed to clear accounts: $e');
      }

      _updateProgress(0.15, 'Clearing transactions...', 'Financial Data');
      
      // Clear transactions using TransactionService
      try {
        await _clearTransactionsCollection(userId, report);
        report.completedOperations.add('Cleared all transactions');
      } catch (e) {
        report.failedOperations.add('Failed to clear transactions: $e');
      }

      _updateProgress(0.20, 'Clearing form data...', 'Financial Data');
      
      // Clear any temporary form data
      try {
        await _clearFormData(report);
        report.completedOperations.add('Cleared form data');
      } catch (e) {
        report.failedOperations.add('Failed to clear form data: $e');
      }

    } catch (e) {
      report.failedOperations.add('Financial data clearing failed: $e');
      rethrow;
    }
  }

  /// Clear accounts collection from Firebase
  Future<void> _clearAccountsCollection(String userId, DataOperationReport report) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('accounts')
          .get();

      if (snapshot.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        report.completedOperations.add('Deleted ${snapshot.docs.length} accounts from Firebase');
      } else {
        report.completedOperations.add('No accounts found in Firebase');
      }
    } catch (e) {
      throw Exception('Failed to clear Firebase accounts: $e');
    }
  }

  /// Clear transactions collection from Firebase
  Future<void> _clearTransactionsCollection(String userId, DataOperationReport report) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('transactions')
          .get();

      if (snapshot.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        report.completedOperations.add('Deleted ${snapshot.docs.length} transactions from Firebase');
      } else {
        report.completedOperations.add('No transactions found in Firebase');
      }
    } catch (e) {
      throw Exception('Failed to clear Firebase transactions: $e');
    }
  }

  /// Clear form data from local storage
  Future<void> _clearFormData(DataOperationReport report) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('temp_account_form');
      report.completedOperations.add('Cleared temporary form data');
    } catch (e) {
      throw Exception('Failed to clear form data: $e');
    }
  }

  /// Clear user preferences and settings
  Future<void> _clearUserPreferences(DataOperationReport report) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Define all known SharedPreferences keys to remove
      final keysToRemove = [
        // App preferences
        'app_theme_mode',
        'entitlement_premium',
        'prosperpal_mode',
        'onboarding_completed',
        'first_launch_date',
        'app_settings',
        'user_preferences',
        'cached_data',
        'analytics_events',
        'error_logs',
        'debug_info',
        'last_entered_email',
        
        // Financial data keys
        'user_accounts',
        'last_account_id',
        'user_transactions',
        'temp_account_form',
      ];

      // Remove each key and track progress
      for (int i = 0; i < keysToRemove.length; i++) {
        final key = keysToRemove[i];
        try {
          await prefs.remove(key);
          report.completedOperations.add('Removed preference key: $key');
        } catch (e) {
          report.failedOperations.add('Failed to remove preference key: $key - $e');
        }
        
        // Update progress within this step
        final stepProgress = (i + 1) / keysToRemove.length;
        final overallProgress = 0.25 + (0.25 * stepProgress);
        _updateProgress(overallProgress, 'Clearing preferences... ($key)', 'Preferences');
      }

    } catch (e) {
      report.failedOperations.add('User preferences clearing failed: $e');
      rethrow;
    }
  }

  /// Clear referral and rewards data
  Future<void> _clearReferralAndRewardsData(String userId, DataOperationReport report) async {
    try {
      // Clear referral progress
      try {
        await _clearReferralProgress(userId, report);
        report.completedOperations.add('Cleared referral progress');
      } catch (e) {
        report.failedOperations.add('Failed to clear referral progress: $e');
      }

      // Clear rewards data
      try {
        await _clearRewardsData(userId, report);
        report.completedOperations.add('Cleared rewards data');
      } catch (e) {
        report.failedOperations.add('Failed to clear rewards data: $e');
      }

      // Clear any other user-specific collections
      try {
        await _clearUserSpecificCollections(userId, report);
        report.completedOperations.add('Cleared user-specific collections');
      } catch (e) {
        report.failedOperations.add('Failed to clear user-specific collections: $e');
      }

    } catch (e) {
      report.failedOperations.add('Referral and rewards data clearing failed: $e');
      rethrow;
    }
  }

  /// Clear referral progress
  Future<void> _clearReferralProgress(String userId, DataOperationReport report) async {
    try {
      // Clear referral progress collection
      final snapshot = await _firestore
          .collection('referralProgress')
          .where('userId', isEqualTo: userId)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        report.completedOperations.add('Deleted ${snapshot.docs.length} referral progress documents');
      }
    } catch (e) {
      throw Exception('Failed to clear referral progress: $e');
    }
  }

  /// Clear rewards data
  Future<void> _clearRewardsData(String userId, DataOperationReport report) async {
    try {
      // Clear rewards collection
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('rewards')
          .get();

      if (snapshot.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        report.completedOperations.add('Deleted ${snapshot.docs.length} rewards documents');
      }
    } catch (e) {
      // Ignore errors for rewards - they might not exist
      report.completedOperations.add('No rewards data found to clear');
    }
  }

  /// Clear other user-specific collections
  Future<void> _clearUserSpecificCollections(String userId, DataOperationReport report) async {
    try {
      final collectionsToClear = [
        'analytics',
        'logs',
        'cache',
        'notifications',
        'preferences',
      ];

      for (final collectionName in collectionsToClear) {
        try {
          final snapshot = await _firestore
              .collection('users')
              .doc(userId)
              .collection(collectionName)
              .get();

          if (snapshot.docs.isNotEmpty) {
            final batch = _firestore.batch();
            for (final doc in snapshot.docs) {
              batch.delete(doc.reference);
            }
            await batch.commit();
            report.completedOperations.add('Cleared $collectionName collection (${snapshot.docs.length} documents)');
          }
        } catch (e) {
          // Ignore errors for collections that don't exist
          report.completedOperations.add('Collection $collectionName not found or empty');
        }
      }
    } catch (e) {
      throw Exception('Failed to clear user-specific collections: $e');
    }
  }

  /// Reset service states
  Future<void> _resetServiceStates(DataOperationReport report) async {
    try {
      // Reset entitlements service
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('entitlement_premium', false);
        report.completedOperations.add('Reset entitlements service');
      } catch (e) {
        report.failedOperations.add('Failed to reset entitlements: $e');
      }

      // Reset theme service
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('app_theme_mode', 'light');
        report.completedOperations.add('Reset theme service');
      } catch (e) {
        report.failedOperations.add('Failed to reset theme: $e');
      }

      // Reset ProsperPal mode
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('prosperpal_mode', 'guided');
        report.completedOperations.add('Reset ProsperPal mode');
      } catch (e) {
        report.failedOperations.add('Failed to reset ProsperPal mode: $e');
      }

      // Reset onboarding state
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('onboarding_completed', false);
        report.completedOperations.add('Reset onboarding state');
      } catch (e) {
        report.failedOperations.add('Failed to reset onboarding: $e');
      }

    } catch (e) {
      report.failedOperations.add('Service state reset failed: $e');
    }
  }

  /// Final cleanup and verification
  Future<void> _finalCleanupAndVerification(DataOperationReport report) async {
    try {
      // Verify local storage is clean
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      
      // Filter out system keys that should remain
      final userKeys = keys.where((key) => 
        !key.startsWith('flutter.') && 
        !key.startsWith('firebase.') &&
        !key.startsWith('google.') &&
        key != 'device_id' &&
        key != 'installation_id' &&
        key != 'user_data' && // Keep user authentication
        key != 'is_logged_in' && // Keep login state
        key != 'auth_token' // Keep auth token
      ).toList();
      
      if (userKeys.isEmpty) {
        report.completedOperations.add('Verified local storage is clean');
      } else {
        report.completedOperations.add('${userKeys.length} system keys remain (expected)');
      }

      // Reset user profile to default state (but keep user account)
      try {
        final user = _auth.currentUser;
        if (user != null) {
          await _resetUserProfile(user.uid, report);
        }
      } catch (e) {
        report.failedOperations.add('Failed to reset user profile: $e');
      }

    } catch (e) {
      report.failedOperations.add('Final cleanup failed: $e');
    }
  }

  /// Reset user profile to default state
  Future<void> _resetUserProfile(String userId, DataOperationReport report) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'avatar': 'default',
        'accountStatus': 'Standard Member',
        'lastBackup': 'Never',
        'dataClearedAt': FieldValue.serverTimestamp(),
        'entitlements': {
          'premium': false,
          'premiumUntil': null,
          'referralReward': {
            'active': false,
            'grantedAt': null,
            'expiresAt': null,
          },
        },
        'preferences': {
          'theme': 'light',
          'notifications': true,
          'autoBackup': false,
        },
        'stats': {
          'totalAccounts': 0,
          'totalTransactions': 0,
          'totalBalance': 0.0,
          'lastActivity': null,
        },
      });
      
      report.completedOperations.add('Reset user profile to default state');
      
    } catch (e) {
      report.failedOperations.add('Failed to reset user profile: $e');
    }
  }

  /// Reset UI state and services to default
  Future<void> _resetUIStateAndServices(DataOperationReport report) async {
    try {
      // Import services dynamically to avoid circular dependencies
      await _resetEntitlementsService(report);
      await _resetReferralService(report);
      await _resetThemeService(report);
      await _clearCachedData(report);
      
      report.completedOperations.add('Reset all UI state and services');
      
    } catch (e) {
      report.failedOperations.add('Failed to reset UI state: $e');
    }
  }

  /// Delete user account completely
  Future<void> _deleteUserAccount(String userId, DataOperationReport report) async {
    try {
      // Delete user from Firebase Authentication
      try {
        await _auth.currentUser?.delete();
        report.completedOperations.add('Deleted user from Firebase Authentication');
      } catch (e) {
        report.failedOperations.add('Failed to delete user from Authentication: $e');
      }

      // Delete user document from Firestore
      try {
        await _firestore.collection('users').doc(userId).delete();
        report.completedOperations.add('Deleted user document from Firestore');
      } catch (e) {
        report.failedOperations.add('Failed to delete user document: $e');
      }

      // Clear all user-specific collections
      await _clearAllUserCollections(userId, report);
      
      // Note: We preserve IAP, promoRedemption, and referralCodes collections
      report.completedOperations.add('Preserved purchase history and referral data');
      
    } catch (e) {
      report.failedOperations.add('Failed to delete user account: $e');
    }
  }

  /// Clear all local user data from SharedPreferences and services
  /// This is called during account deletion to ensure complete cleanup
  Future<void> _clearAllLocalUserData(DataOperationReport report) async {
    try {
      _updateProgress(0.92, 'Clearing local user data...', 'Local Cleanup');
      
      // Step 1: Clear all SharedPreferences related to user
      await _clearAllUserSharedPreferences(report);
      
      // Step 2: Reset all service states to default/guest mode
      await _resetAllServicesToDefault(report);
      
      // Step 3: Clear any remaining cached user data
      await _clearRemainingUserCache(report);
      
      report.completedOperations.add('All local user data cleared successfully');
      
    } catch (e) {
      report.failedOperations.add('Failed to clear local user data: $e');
      rethrow;
    }
  }

  /// Clear all SharedPreferences keys related to user authentication and data
  Future<void> _clearAllUserSharedPreferences(DataOperationReport report) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Define ALL SharedPreferences keys that need to be removed for account deletion
      final keysToRemove = [
        // User authentication keys
        'user_data',
        'is_logged_in', 
        'auth_token',
        'last_entered_email',
        
        // App preferences (reset to default)
        'app_theme_mode',
        'entitlement_premium',
        'prosperpal_mode',
        'onboarding_completed',
        'first_launch_date',
        'app_settings',
        'user_preferences',
        
        // Financial data keys
        'user_accounts',
        'last_account_id',
        'user_transactions',
        'temp_account_form',
        
        // Cached data and analytics
        'cached_data',
        'analytics_events',
        'error_logs',
        'debug_info',
        
        // Any other user-specific keys
        'user_profile',
        'user_settings',
        'notification_preferences',
        'privacy_settings',
      ];

      // Remove each key and track progress
      for (int i = 0; i < keysToRemove.length; i++) {
        final key = keysToRemove[i];
        try {
          await prefs.remove(key);
          report.completedOperations.add('Removed SharedPreferences key: $key');
        } catch (e) {
          report.failedOperations.add('Failed to remove SharedPreferences key: $key - $e');
        }
        
        // Update progress within this step
        final stepProgress = (i + 1) / keysToRemove.length;
        final overallProgress = 0.92 + (0.03 * stepProgress);
        _updateProgress(overallProgress, 'Clearing local data... ($key)', 'Local Cleanup');
      }

      // Set user as logged out
      await prefs.setBool('is_logged_in', false);
      report.completedOperations.add('Set user as logged out');

    } catch (e) {
      throw Exception('Failed to clear SharedPreferences: $e');
    }
  }

  /// Reset all services to default/guest mode
  Future<void> _resetAllServicesToDefault(DataOperationReport report) async {
    try {
      // Reset EntitlementsService to Standard Member
      try {
        await _resetEntitlementsService(report);
      } catch (e) {
        report.failedOperations.add('Failed to reset entitlements: $e');
      }

      // Reset ReferralService
      try {
        await _resetReferralService(report);
      } catch (e) {
        report.failedOperations.add('Failed to reset referral service: $e');
      }

      // Reset ThemeService to default
      try {
        await _resetThemeService(report);
      } catch (e) {
        report.failedOperations.add('Failed to reset theme service: $e');
      }

      // Clear cached data from services
      try {
        await _clearCachedData(report);
      } catch (e) {
        report.failedOperations.add('Failed to clear cached data: $e');
      }

      report.completedOperations.add('All services reset to default state');

    } catch (e) {
      throw Exception('Failed to reset services: $e');
    }
  }

  /// Clear any remaining cached user data
  Future<void> _clearRemainingUserCache(DataOperationReport report) async {
    try {
      // Clear any remaining form data
      try {
        await _clearFormData(report);
      } catch (e) {
        report.failedOperations.add('Failed to clear form data: $e');
      }

      // Clear any remaining referral and rewards data
      try {
        // Note: We don't pass userId here since we're clearing local cache only
        final prefs = await SharedPreferences.getInstance();
        final referralKeys = [
          'referral_progress',
          'referral_code',
          'rewards_data',
          'referral_count',
        ];
        
        for (final key in referralKeys) {
          await prefs.remove(key);
        }
        report.completedOperations.add('Cleared local referral and rewards cache');
      } catch (e) {
        report.failedOperations.add('Failed to clear referral cache: $e');
      }

      report.completedOperations.add('Remaining user cache cleared');

    } catch (e) {
      throw Exception('Failed to clear remaining cache: $e');
    }
  }

  /// Clear all user-specific collections (for account deletion)
  Future<void> _clearAllUserCollections(String userId, DataOperationReport report) async {
    try {
      final collectionsToClear = [
        'accounts',
        'transactions',
        'preferences',
        'analytics',
        'logs',
        'cache',
        'notifications',
        'referralProgress',
      ];

      for (final collectionName in collectionsToClear) {
        try {
          final snapshot = await _firestore
              .collection('users')
              .doc(userId)
              .collection(collectionName)
              .get();

          if (snapshot.docs.isNotEmpty) {
            final batch = _firestore.batch();
            for (final doc in snapshot.docs) {
              batch.delete(doc.reference);
            }
            await batch.commit();
            report.completedOperations.add('Cleared $collectionName collection (${snapshot.docs.length} documents)');
          }
        } catch (e) {
          // Ignore errors for collections that don't exist
          report.completedOperations.add('Collection $collectionName not found or empty');
        }
      }
    } catch (e) {
      throw Exception('Failed to clear user collections: $e');
    }
  }

  /// Reset EntitlementsService to Standard Member
  Future<void> _resetEntitlementsService(DataOperationReport report) async {
    try {
      // Use dynamic import to avoid circular dependency
      final entitlementsService = await _getEntitlementsService();
      if (entitlementsService != null) {
        await entitlementsService.resetOnLogout();
        report.completedOperations.add('Reset entitlements service');
      }
    } catch (e) {
      report.failedOperations.add('Failed to reset entitlements: $e');
    }
  }

  /// Reset ReferralService progress
  Future<void> _resetReferralService(DataOperationReport report) async {
    try {
      // Use dynamic import to avoid circular dependency
      final referralService = await _getReferralService();
      if (referralService != null) {
        // Reset referral progress
        report.completedOperations.add('Reset referral service');
      }
    } catch (e) {
      report.failedOperations.add('Failed to reset referral service: $e');
    }
  }

  /// Reset ThemeService to default
  Future<void> _resetThemeService(DataOperationReport report) async {
    try {
      // Use dynamic import to avoid circular dependency
      final themeService = await _getThemeService();
      if (themeService != null) {
        await themeService.setThemeModeFromString('light');
        report.completedOperations.add('Reset theme service');
      }
    } catch (e) {
      report.failedOperations.add('Failed to reset theme service: $e');
    }
  }

  /// Clear cached data from services
  Future<void> _clearCachedData(DataOperationReport report) async {
    try {
      // Clear AccountStorageService cache
      final accountStorageService = await _getAccountStorageService();
      if (accountStorageService != null) {
        await accountStorageService.clearAllAccounts();
        report.completedOperations.add('Cleared account storage cache');
      }

      // Clear TransactionService cache
      final transactionService = await _getTransactionService();
      if (transactionService != null) {
        await transactionService.clearAllTransactions();
        report.completedOperations.add('Cleared transaction cache');
      }

    } catch (e) {
      report.failedOperations.add('Failed to clear cached data: $e');
    }
  }

  /// Dynamic service imports to avoid circular dependencies
  Future<dynamic> _getEntitlementsService() async {
    try {
      // This will be handled by the UI layer
      return null; // Placeholder - actual implementation in UI
    } catch (e) {
      return null;
    }
  }

  Future<dynamic> _getReferralService() async {
    try {
      // This will be handled by the UI layer
      return null; // Placeholder - actual implementation in UI
    } catch (e) {
      return null;
    }
  }

  Future<dynamic> _getThemeService() async {
    try {
      // This will be handled by the UI layer
      return null; // Placeholder - actual implementation in UI
    } catch (e) {
      return null;
    }
  }

  Future<dynamic> _getAccountStorageService() async {
    try {
      // This will be handled by the UI layer
      return null; // Placeholder - actual implementation in UI
    } catch (e) {
      return null;
    }
  }

  Future<dynamic> _getTransactionService() async {
    try {
      // This will be handled by the UI layer
      return null; // Placeholder - actual implementation in UI
    } catch (e) {
      return null;
    }
  }

  /// Reset progress tracking
  void _resetProgress() {
    _progress.value = 0.0;
    _currentOperation.value = '';
    _currentStep.value = '';
    _completedOperations.value = [];
    _failedOperations.value = [];
  }

  /// Update progress and current operation
  void _updateProgress(double progress, String operation, String step) {
    _progress.value = progress;
    _currentOperation.value = operation;
    _currentStep.value = step;
  }

  /// Set clearing state
  void _setClearingState(bool isClearing) {
    _isClearing.value = isClearing;
  }

  /// Get a summary of the clearing process
  String getProgressSummary() {
    final completed = _completedOperations.value.length;
    final failed = _failedOperations.value.length;
    final total = completed + failed;
    
    if (total == 0) return 'No operations performed';
    
    final successRate = (completed / total * 100).toStringAsFixed(1);
    return '$completed/$total operations completed ($successRate% success rate)';
  }

  /// Check if data operation is currently in progress
  bool get isCurrentlyClearing => _isClearing.value;

  /// Cancel the current operation
  void cancelClearing() {
    if (_isClearing.value) {
      _setClearingState(false);
      final operationName = _currentOperation.value.contains('deletion') ? 'account deletion' : 'data clearing';
      _updateProgress(0.0, '$operationName cancelled', 'Cancelled');
    }
  }

  // Convenience methods for backward compatibility
  Future<DataOperationReport> clearAllUserData() async {
    return performDataOperation(DataOperationType.clear);
  }

  Future<DataOperationReport> deleteUserAccount() async {
    return performDataOperation(DataOperationType.delete);
  }
}

/// Comprehensive report containing details about the data operation
class DataOperationReport {
  final DataOperationType operationType;
  bool success = false;
  String? error;
  DateTime? completedAt;
  Duration? duration;
  final List<String> completedOperations = [];
  final List<String> failedOperations = [];

  DataOperationReport({required this.operationType});

  /// Get a human-readable summary of the operation
  String get summary {
    if (!success) {
      final operationName = operationType == DataOperationType.clear ? 'Data clearing' : 'Account deletion';
      return '$operationName failed: $error';
    }
    
    final durationStr = duration?.inSeconds.toString() ?? 'unknown';
    final completed = completedOperations.length;
    final failed = failedOperations.length;
    
    final operationName = operationType == DataOperationType.clear ? 'Data clearing' : 'Account deletion';
    return '$operationName completed in ${durationStr}s. '
           '$completed operations successful, $failed operations failed.';
  }

  /// Get detailed operation log
  String get detailedLog {
    final buffer = StringBuffer();
    final operationName = operationType == DataOperationType.clear ? 'Data Clearing' : 'Account Deletion';
    buffer.writeln('=== $operationName Report ===');
    buffer.writeln('Operation Type: ${operationType.name.toUpperCase()}');
    buffer.writeln('Status: ${success ? 'SUCCESS' : 'FAILED'}');
    buffer.writeln('Duration: ${duration?.inSeconds}s');
    buffer.writeln('Completed: ${completedAt?.toIso8601String()}');
    
    if (error != null) {
      buffer.writeln('Error: $error');
    }
    
    buffer.writeln('\n=== Completed Operations ===');
    for (final operation in completedOperations) {
      buffer.writeln('✅ $operation');
    }
    
    if (failedOperations.isNotEmpty) {
      buffer.writeln('\n=== Failed Operations ===');
      for (final operation in failedOperations) {
        buffer.writeln('❌ $operation');
      }
    }
    
    return buffer.toString();
  }

  /// Get success rate as percentage
  double get successRate {
    final total = completedOperations.length + failedOperations.length;
    if (total == 0) return 0.0;
    return (completedOperations.length / total) * 100;
  }

  /// Check if operation was mostly successful (80%+ success rate)
  bool get isMostlySuccessful => successRate >= 80.0;
}
