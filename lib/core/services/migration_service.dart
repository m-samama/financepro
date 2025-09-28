import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for managing data migration and rollback capabilities
/// Handles gradual migration from hardcoded to Firebase content
class MigrationService {
  static const String _serviceName = 'MigrationService';
  
  // SharedPreferences keys
  static const String _migrationStatusKey = 'migration_status';
  static const String _migrationVersionKey = 'migration_version';
  static const String _rollbackDataKey = 'rollback_data';
  
  static final MigrationService _instance = MigrationService._internal();
  factory MigrationService() => _instance;
  MigrationService._internal();
  
  static MigrationService get instance => _instance;
  
  StreamController<Map<String, dynamic>>? _migrationController;
  Map<String, dynamic> _migrationStatus = {};
  String _currentVersion = '1.0.0';
  Map<String, dynamic> _rollbackData = {};
  
  /// Initialize the migration service
  Future<void> initialize() async {
    try {
      print('$_serviceName: 🔧 Initializing migration service...');
      
      // Initialize migration controller
      _migrationController = StreamController<Map<String, dynamic>>.broadcast();
      
      // Load migration status
      await _loadMigrationStatus();
      
      // Check for pending migrations
      await _checkPendingMigrations();
      
      print('$_serviceName: ✅ Migration service initialized');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to initialize: $e');
      rethrow;
    }
  }
  
  /// Load migration status from SharedPreferences
  Future<void> _loadMigrationStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      final statusJson = prefs.getString(_migrationStatusKey);
      if (statusJson != null) {
        _migrationStatus = jsonDecode(statusJson);
      } else {
        // Initialize default status
        _migrationStatus = {
          'rewards': 'pending',
          'achievements': 'pending',
          'activities': 'pending',
          'global': 'pending',
        };
      }
      
      _currentVersion = prefs.getString(_migrationVersionKey) ?? '1.0.0';
      
      final rollbackJson = prefs.getString(_rollbackDataKey);
      if (rollbackJson != null) {
        _rollbackData = jsonDecode(rollbackJson);
      }
      
      print('$_serviceName: 📊 Migration status loaded');
      print('$_serviceName: Current version: $_currentVersion');
      print('$_serviceName: Status: $_migrationStatus');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to load migration status: $e');
    }
  }
  
  /// Check for pending migrations
  Future<void> _checkPendingMigrations() async {
    try {
      print('$_serviceName: 🔍 Checking for pending migrations...');
      
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('checkMigrationStatus');
      
      final result = await callable.call({
        'currentVersion': _currentVersion,
        'migrationStatus': _migrationStatus,
      });
      
      if (result.data['success'] == true) {
        final updates = result.data['data']['updates'] ?? {};
        final newVersion = result.data['data']['version'] ?? _currentVersion;
        
        if (updates.isNotEmpty || newVersion != _currentVersion) {
          await _handleMigrationUpdates(updates, newVersion);
        }
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to check pending migrations: $e');
    }
  }
  
  /// Handle migration updates
  Future<void> _handleMigrationUpdates(Map<String, dynamic> updates, String newVersion) async {
    try {
      print('$_serviceName: 🔄 Handling migration updates...');
      
      // Update migration status
      _migrationStatus = {..._migrationStatus, ...updates};
      _currentVersion = newVersion;
      
      // Save to SharedPreferences
      await _saveMigrationStatus();
      
      // Notify listeners
      _migrationController?.add({
        'type': 'migration_update',
        'updates': updates,
        'version': newVersion,
        'timestamp': DateTime.now().toIso8601String(),
      });
      
      print('$_serviceName: ✅ Migration updates handled');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to handle migration updates: $e');
    }
  }
  
  /// Save migration status to SharedPreferences
  Future<void> _saveMigrationStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      await prefs.setString(_migrationStatusKey, jsonEncode(_migrationStatus));
      await prefs.setString(_migrationVersionKey, _currentVersion);
      
      print('$_serviceName: 💾 Migration status saved');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to save migration status: $e');
    }
  }
  
  /// Start migration for a specific content type
  Future<bool> startMigration(String contentType) async {
    try {
      print('$_serviceName: 🚀 Starting migration for $contentType...');
      
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('startMigration');
      
      final result = await callable.call({
        'contentType': contentType,
        'currentVersion': _currentVersion,
      });
      
      if (result.data['success'] == true) {
        // Update local status
        _migrationStatus[contentType] = 'in_progress';
        await _saveMigrationStatus();
        
        // Notify listeners
        _migrationController?.add({
          'type': 'migration_started',
          'contentType': contentType,
          'timestamp': DateTime.now().toIso8601String(),
        });
        
        print('$_serviceName: ✅ Migration started for $contentType');
        return true;
      } else {
        print('$_serviceName: ❌ Failed to start migration for $contentType: ${result.data['message']}');
        return false;
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to start migration for $contentType: $e');
      return false;
    }
  }
  
  /// Complete migration for a specific content type
  Future<bool> completeMigration(String contentType) async {
    try {
      print('$_serviceName: ✅ Completing migration for $contentType...');
      
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('completeMigration');
      
      final result = await callable.call({
        'contentType': contentType,
        'currentVersion': _currentVersion,
      });
      
      if (result.data['success'] == true) {
        // Update local status
        _migrationStatus[contentType] = 'completed';
        await _saveMigrationStatus();
        
        // Notify listeners
        _migrationController?.add({
          'type': 'migration_completed',
          'contentType': contentType,
          'timestamp': DateTime.now().toIso8601String(),
        });
        
        print('$_serviceName: ✅ Migration completed for $contentType');
        return true;
      } else {
        print('$_serviceName: ❌ Failed to complete migration for $contentType: ${result.data['message']}');
        return false;
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to complete migration for $contentType: $e');
      return false;
    }
  }
  
  /// Rollback migration for a specific content type
  Future<bool> rollbackMigration(String contentType) async {
    try {
      print('$_serviceName: 🔄 Rolling back migration for $contentType...');
      
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('rollbackMigration');
      
      final result = await callable.call({
        'contentType': contentType,
        'currentVersion': _currentVersion,
        'rollbackData': _rollbackData,
      });
      
      if (result.data['success'] == true) {
        // Update local status
        _migrationStatus[contentType] = 'rolled_back';
        await _saveMigrationStatus();
        
        // Notify listeners
        _migrationController?.add({
          'type': 'migration_rolled_back',
          'contentType': contentType,
          'timestamp': DateTime.now().toIso8601String(),
        });
        
        print('$_serviceName: ✅ Migration rolled back for $contentType');
        return true;
      } else {
        print('$_serviceName: ❌ Failed to rollback migration for $contentType: ${result.data['message']}');
        return false;
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to rollback migration for $contentType: $e');
      return false;
    }
  }
  
  /// Get migration status
  Map<String, dynamic> get migrationStatus => Map.from(_migrationStatus);
  
  /// Get current version
  String get currentVersion => _currentVersion;
  
  /// Check if migration is in progress
  bool isMigrationInProgress(String contentType) {
    return _migrationStatus[contentType] == 'in_progress';
  }
  
  /// Check if migration is completed
  bool isMigrationCompleted(String contentType) {
    return _migrationStatus[contentType] == 'completed';
  }
  
  /// Check if migration is pending
  bool isMigrationPending(String contentType) {
    return _migrationStatus[contentType] == 'pending';
  }
  
  /// Get migration progress
  Map<String, dynamic> get migrationProgress {
    final total = _migrationStatus.length;
    final completed = _migrationStatus.values.where((status) => status == 'completed').length;
    final inProgress = _migrationStatus.values.where((status) => status == 'in_progress').length;
    final pending = _migrationStatus.values.where((status) => status == 'pending').length;
    
    return {
      'total': total,
      'completed': completed,
      'inProgress': inProgress,
      'pending': pending,
      'percentage': total > 0 ? (completed / total * 100).round() : 0,
    };
  }
  
  /// Get migration summary
  Map<String, dynamic> get migrationSummary {
    return {
      'version': _currentVersion,
      'status': _migrationStatus,
      'progress': migrationProgress,
      'hasUpdates': _migrationStatus.values.any((status) => status == 'pending'),
      'hasInProgress': _migrationStatus.values.any((status) => status == 'in_progress'),
    };
  }
  
  /// Stream of migration events
  Stream<Map<String, dynamic>> get migrationStream {
    return _migrationController?.stream ?? Stream.empty();
  }
  
  /// Force check for updates
  Future<void> forceCheckForUpdates() async {
    try {
      print('$_serviceName: 🔍 Force checking for updates...');
      
      await _checkPendingMigrations();
      
      print('$_serviceName: ✅ Force check completed');
      
    } catch (e) {
      print('$_serviceName: ❌ Force check failed: $e');
    }
  }
  
  /// Reset migration status
  Future<void> resetMigrationStatus() async {
    try {
      print('$_serviceName: 🔄 Resetting migration status...');
      
      _migrationStatus = {
        'rewards': 'pending',
        'achievements': 'pending',
        'activities': 'pending',
        'global': 'pending',
      };
      
      await _saveMigrationStatus();
      
      // Notify listeners
      _migrationController?.add({
        'type': 'migration_reset',
        'timestamp': DateTime.now().toIso8601String(),
      });
      
      print('$_serviceName: ✅ Migration status reset');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to reset migration status: $e');
    }
  }
  
  /// Dispose resources
  void dispose() {
    _migrationController?.close();
    _migrationController = null;
  }
}

