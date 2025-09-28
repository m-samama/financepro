import 'dart:async';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Service for managing cache invalidation using Firebase Remote Config
/// Provides version-based cache invalidation for global content
class CacheInvalidationService {
  static const String _serviceName = 'CacheInvalidationService';
  
  // Remote Config keys
  static const String _rewardsVersionKey = 'rewards_version';
  static const String _achievementsVersionKey = 'achievements_version';
  static const String _activitiesVersionKey = 'activities_version';
  static const String _globalVersionKey = 'global_content_version';
  
  // Local storage keys
  static const String _localRewardsVersionKey = 'local_rewards_version';
  static const String _localAchievementsVersionKey = 'local_achievements_version';
  static const String _localActivitiesVersionKey = 'local_activities_version';
  static const String _localGlobalVersionKey = 'local_global_version';
  
  static final CacheInvalidationService _instance = CacheInvalidationService._internal();
  factory CacheInvalidationService() => _instance;
  CacheInvalidationService._internal();
  
  static CacheInvalidationService get instance => _instance;
  
  FirebaseRemoteConfig? _remoteConfig;
  StreamController<Map<String, int>>? _versionController;
  Map<String, int> _currentVersions = {};
  
  /// Initialize the cache invalidation service
  Future<void> initialize() async {
    try {
      print('$_serviceName: 🔧 Initializing cache invalidation service...');
      
      // Initialize Remote Config
      _remoteConfig = FirebaseRemoteConfig.instance;
      
      // Set default values
      await _remoteConfig!.setDefaults({
        _rewardsVersionKey: 1,
        _achievementsVersionKey: 1,
        _activitiesVersionKey: 1,
        _globalVersionKey: 1,
      });
      
      // Set fetch timeout
      await _remoteConfig!.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(minutes: 1),
      ));
      
      // Fetch and activate
      await _remoteConfig!.fetchAndActivate();
      
      // Initialize version controller
      _versionController = StreamController<Map<String, int>>.broadcast();
      
      // Load current versions
      await _loadCurrentVersions();
      
      print('$_serviceName: ✅ Cache invalidation service initialized');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to initialize: $e');
      rethrow;
    }
  }
  
  /// Load current versions from Remote Config and local storage
  Future<void> _loadCurrentVersions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Get remote versions
      final remoteRewardsVersion = _remoteConfig!.getInt(_rewardsVersionKey);
      final remoteAchievementsVersion = _remoteConfig!.getInt(_achievementsVersionKey);
      final remoteActivitiesVersion = _remoteConfig!.getInt(_activitiesVersionKey);
      final remoteGlobalVersion = _remoteConfig!.getInt(_globalVersionKey);
      
      // Get local versions
      final localRewardsVersion = prefs.getInt(_localRewardsVersionKey) ?? 0;
      final localAchievementsVersion = prefs.getInt(_localAchievementsVersionKey) ?? 0;
      final localActivitiesVersion = prefs.getInt(_localActivitiesVersionKey) ?? 0;
      final localGlobalVersion = prefs.getInt(_localGlobalVersionKey) ?? 0;
      
      _currentVersions = {
        'rewards': remoteRewardsVersion,
        'achievements': remoteAchievementsVersion,
        'activities': remoteActivitiesVersion,
        'global': remoteGlobalVersion,
        'local_rewards': localRewardsVersion,
        'local_achievements': localAchievementsVersion,
        'local_activities': localActivitiesVersion,
        'local_global': localGlobalVersion,
      };
      
      print('$_serviceName: 📊 Current versions loaded');
      print('$_serviceName: Remote - Rewards: $remoteRewardsVersion, Achievements: $remoteAchievementsVersion, Activities: $remoteActivitiesVersion, Global: $remoteGlobalVersion');
      print('$_serviceName: Local - Rewards: $localRewardsVersion, Achievements: $localAchievementsVersion, Activities: $localActivitiesVersion, Global: $localGlobalVersion');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to load versions: $e');
    }
  }
  
  /// Check if content needs to be refreshed
  Future<Map<String, bool>> checkForUpdates() async {
    try {
      print('$_serviceName: 🔍 Checking for content updates...');
      
      // Fetch latest Remote Config
      await _remoteConfig!.fetchAndActivate();
      
      // Reload versions
      await _loadCurrentVersions();
      
      final prefs = await SharedPreferences.getInstance();
      final updates = <String, bool>{};
      
      // Check each content type
      updates['rewards'] = _currentVersions['rewards']! > (_currentVersions['local_rewards'] ?? 0);
      updates['achievements'] = _currentVersions['achievements']! > (_currentVersions['local_achievements'] ?? 0);
      updates['activities'] = _currentVersions['activities']! > (_currentVersions['local_activities'] ?? 0);
      updates['global'] = _currentVersions['global']! > (_currentVersions['local_global'] ?? 0);
      
      print('$_serviceName: 📋 Update check results: $updates');
      
      return updates;
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to check for updates: $e');
      return {
        'rewards': false,
        'achievements': false,
        'activities': false,
        'global': false,
      };
    }
  }
  
  /// Mark content as updated (update local versions)
  Future<void> markContentUpdated(String contentType) async {
    try {
      print('$_serviceName: ✅ Marking $contentType as updated');
      
      final prefs = await SharedPreferences.getInstance();
      final remoteVersion = _currentVersions[contentType] ?? 1;
      
      switch (contentType) {
        case 'rewards':
          await prefs.setInt(_localRewardsVersionKey, remoteVersion);
          break;
        case 'achievements':
          await prefs.setInt(_localAchievementsVersionKey, remoteVersion);
          break;
        case 'activities':
          await prefs.setInt(_localActivitiesVersionKey, remoteVersion);
          break;
        case 'global':
          await prefs.setInt(_localGlobalVersionKey, remoteVersion);
          break;
      }
      
      // Update local versions
      _currentVersions['local_$contentType'] = remoteVersion;
      
      // Notify listeners
      _versionController?.add(Map.from(_currentVersions));
      
      print('$_serviceName: ✅ $contentType marked as updated (version: $remoteVersion)');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to mark $contentType as updated: $e');
    }
  }
  
  /// Get current version for a content type
  int getCurrentVersion(String contentType) {
    return _currentVersions[contentType] ?? 1;
  }
  
  /// Get local version for a content type
  int getLocalVersion(String contentType) {
    return _currentVersions['local_$contentType'] ?? 0;
  }
  
  /// Check if specific content type needs update
  bool needsUpdate(String contentType) {
    final remoteVersion = getCurrentVersion(contentType);
    final localVersion = getLocalVersion(contentType);
    return remoteVersion > localVersion;
  }
  
  /// Force refresh all content
  Future<void> forceRefresh() async {
    try {
      print('$_serviceName: 🔄 Force refreshing all content...');
      
      // Fetch latest Remote Config
      await _remoteConfig!.fetchAndActivate();
      
      // Reload versions
      await _loadCurrentVersions();
      
      // Notify listeners
      _versionController?.add(Map.from(_currentVersions));
      
      print('$_serviceName: ✅ Force refresh completed');
      
    } catch (e) {
      print('$_serviceName: ❌ Force refresh failed: $e');
    }
  }
  
  /// Stream of version changes
  Stream<Map<String, int>> get versionStream {
    return _versionController?.stream ?? Stream.empty();
  }
  
  /// Get all current versions
  Map<String, int> get currentVersions => Map.from(_currentVersions);
  
  /// Check if any content needs update
  bool get hasUpdates {
    return needsUpdate('rewards') || 
           needsUpdate('achievements') || 
           needsUpdate('activities') || 
           needsUpdate('global');
  }
  
  /// Get update summary
  Map<String, dynamic> get updateSummary {
    return {
      'hasUpdates': hasUpdates,
      'rewards': {
        'needsUpdate': needsUpdate('rewards'),
        'current': getCurrentVersion('rewards'),
        'local': getLocalVersion('rewards'),
      },
      'achievements': {
        'needsUpdate': needsUpdate('achievements'),
        'current': getCurrentVersion('achievements'),
        'local': getLocalVersion('achievements'),
      },
      'activities': {
        'needsUpdate': needsUpdate('activities'),
        'current': getCurrentVersion('activities'),
        'local': getLocalVersion('activities'),
      },
      'global': {
        'needsUpdate': needsUpdate('global'),
        'current': getCurrentVersion('global'),
        'local': getLocalVersion('global'),
      },
    };
  }
  
  /// Dispose resources
  void dispose() {
    _versionController?.close();
    _versionController = null;
  }
}

