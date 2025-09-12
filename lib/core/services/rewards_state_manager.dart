import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/app_export.dart';
import 'user_rewards_service.dart';

/// State manager that coordinates between UI and data provider
/// Handles premium status changes, data loading, and state updates
class RewardsStateManager extends ChangeNotifier {
  static const String _serviceName = 'RewardsStateManager';
  
  // Singleton instance
  static final RewardsStateManager _instance = RewardsStateManager._internal();
  factory RewardsStateManager() => _instance;
  RewardsStateManager._internal();

  // Data provider instance
  final RewardsDataProvider _dataProvider = RewardsDataProvider.instance;

  // Current state
  RewardsData? _currentData;
  bool _isLoading = false;
  String? _error;
  String _dataSource = 'mock';
  bool _isPremium = false;

  // Stream subscriptions
  StreamSubscription<RewardsData>? _dataSubscription;
  StreamSubscription<String>? _dataSourceSubscription;
  // Note: ValueNotifier.addListener returns void, so we don't store a subscription

  /// Get the singleton instance
  static RewardsStateManager get instance => _instance;

  /// Current rewards data
  RewardsData? get currentData => _currentData;

  /// Loading state
  bool get isLoading => _isLoading;

  /// Error state
  String? get error => _error;

  /// Current data source
  String get dataSource => _dataSource;

  /// Premium status
  bool get isPremium => _isPremium;

  /// Check if data is available
  bool get hasData => _currentData != null;

  /// Get data source info for UI display
  String get dataSourceInfo => _dataProvider.getDataSourceInfo();

  /// Initialize the state manager
  Future<void> initialize() async {
    try {
      print('$_serviceName: Initializing...');
      
      // Get initial premium status
      _isPremium = EntitlementsService.instance.isPremium.value;
      
      // Set up premium status listener (returns void, no subscription needed)
      EntitlementsService.instance.isPremium.addListener(_onPremiumStatusChanged);
      
      // Set up data stream listeners
      _dataSubscription = _dataProvider.dataStream.listen(_onDataUpdated);
      _dataSourceSubscription = _dataProvider.dataSourceStream.listen(_onDataSourceChanged);
      
      // Load initial data
      await _loadData();
      
      print('$_serviceName: Initialization complete');
      
    } catch (e) {
      print('$_serviceName: Error during initialization: $e');
      _setError('Initialization failed: $e');
    }
  }

  /// Load data based on current premium status
  Future<void> _loadData() async {
    try {
      print('$_serviceName: 📥 _loadData called for premium status: $_isPremium');
      _setLoading(true);
      _clearError();
      
      print('$_serviceName: 🚀 Calling data provider getRewardsData with premium status: $_isPremium');
      final data = await _dataProvider.getRewardsData(_isPremium);
      
      if (data != null) {
        print('$_serviceName: ✅ Data provider returned data successfully');
        _updateData(data);
      } else {
        print('$_serviceName: ⚠️ Data provider returned null data');
      }
      
      _setLoading(false);
      print('$_serviceName: ✅ _loadData completed successfully');
      
    } catch (e) {
      print('$_serviceName: ❌ Error loading data: $e');
      _setError('Failed to load data: $e');
      _setLoading(false);
    }
  }

  /// Handle premium status changes
  void _onPremiumStatusChanged() {
    final newPremiumStatus = EntitlementsService.instance.isPremium.value;
    print('$_serviceName: 🔔 _onPremiumStatusChanged called - new status: $newPremiumStatus (current: $_isPremium)');
    
    if (newPremiumStatus != _isPremium) {
      print('$_serviceName: 🔄 Premium status changed: $_isPremium → $newPremiumStatus');
      
      // If user just became premium, ensure they have initial achievements
      if (!_isPremium && newPremiumStatus) {
        print('$_serviceName: 🎉 User just became premium! Ensuring initial achievements...');
        _ensureInitialAchievementsAsync();
      }
      
      _isPremium = newPremiumStatus;
      
      // Reload data with new premium status - handle async properly
      print('$_serviceName: 🚀 Premium status changed, triggering data reload...');
      _loadData().catchError((e) {
        print('$_serviceName: ❌ Error reloading data after premium change: $e');
      });
      
      print('$_serviceName: 📢 Notifying listeners of premium status change');
      notifyListeners();
    } else {
      print('$_serviceName: ℹ️ Premium status unchanged, no action needed');
    }
  }

  /// Non-blocking achievement check for new premium users
  void _ensureInitialAchievementsAsync() {
    print('$_serviceName: 🔍 _ensureInitialAchievementsAsync called');
    
    UserRewardsService.ensureInitialAchievements().catchError((error) {
      print('$_serviceName: ❌ Failed to ensure initial achievements: $error');
      print('$_serviceName: ❌ Error type: ${error.runtimeType}');
      // Don't block UI - achievements will be created when user opens rewards screen
      // This is just a proactive attempt to create them immediately
    });
  }

  /// Handle data updates from provider
  void _onDataUpdated(RewardsData data) {
    print('$_serviceName: Data updated from provider');
    _updateData(data);
  }

  /// Handle data source changes from provider
  void _onDataSourceChanged(String dataSource) {
    print('$_serviceName: Data source changed: $dataSource');
    _dataSource = dataSource;
    notifyListeners();
  }

  /// Update current data
  void _updateData(RewardsData data) {
    _currentData = data;
    print('$_serviceName: Data updated - ${data.achievements.length} achievements, ${data.availableRewards.length} rewards, ${data.recentActivities.length} activities');
    notifyListeners();
  }

  /// Set loading state
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  /// Set error state
  void _setError(String errorMessage) {
    _error = errorMessage;
    notifyListeners();
  }

  /// Clear error state
  void _clearError() {
    _error = null;
    notifyListeners();
  }

  /// Refresh data (manual refresh)
  Future<void> refreshData() async {
    try {
      print('$_serviceName: 🔄 Manual refresh requested');
      print('$_serviceName: 📊 Current state - isPremium: $_isPremium, dataSource: $_dataSource, hasData: $hasData');
      
      _setLoading(true);
      _clearError();
      
      // Force refresh (bypass cache)
      print('$_serviceName: 🚀 Calling data provider forceRefreshData with premium status: $_isPremium');
      final data = await _dataProvider.forceRefreshData(_isPremium);
      print('$_serviceName: ✅ Data provider returned data: ${data != null ? 'success' : 'null'}');
      
      _updateData(data);
      print('$_serviceName: ✅ Data updated in state manager');
      
      _setLoading(false);
      print('$_serviceName: ✅ Refresh completed successfully');
      
    } catch (e) {
      print('$_serviceName: ❌ Error during manual refresh: $e');
      _setError('Refresh failed: $e');
      _setLoading(false);
    }
  }

  /// Get data as Map (for backward compatibility)
  Map<String, dynamic>? getDataAsMap() {
    if (_currentData == null) return null;
    
    return {
      "totalPoints": _currentData!.totalPoints,
      "premiumStatus": _currentData!.premiumStatus,
      "achievements": _currentData!.achievements.map((a) => a.toMap()).toList(),
      "availableRewards": _currentData!.availableRewards.map((r) => r.toMap()).toList(),
      "recentActivities": _currentData!.recentActivities.map((a) => a.toMap()).toList(),
      "dataSource": _dataSource,
      "isLoading": _isLoading,
      "error": _error,
    };
  }

  /// Get achievements list
  List<Achievement> get achievements => _currentData?.achievements ?? [];

  /// Get rewards list
  List<Reward> get rewards => _currentData?.availableRewards ?? [];

  /// Get activities list
  List<Activity> get activities => _currentData?.recentActivities ?? [];

  /// Get total points
  int get totalPoints => _currentData?.totalPoints ?? 0;

  /// Check if data needs refresh
  bool get needsRefresh => _dataProvider.needsRefresh;

  /// Get cache age
  Duration? get cacheAge => _dataProvider.cacheAge;

  /// Get service status for debugging
  Map<String, dynamic> getServiceStatus() {
    return {
      "stateManagerInfo": "$_serviceName - Coordinates UI and data provider",
      "currentDataExists": hasData,
      "isLoading": _isLoading,
      "error": _error,
      "dataSource": _dataSource,
      "isPremium": _isPremium,
      "needsRefresh": needsRefresh,
      "cacheAge": cacheAge?.inSeconds,
      "dataProviderStatus": _dataProvider.getServiceStatus(),
    };
  }

  /// Track user activity (for real data)
  Future<bool> trackActivity({
    required String type,
    required String name,
    required String description,
    required int points,
    String? url,
  }) async {
    try {
      if (_isPremium && _dataSource == 'real') {
        // Use real service to track activity
        final success = await UserRewardsService.trackUserActivity(
          type: type,
          name: name,
          description: description,
          points: points,
          url: url,
        );
        
        if (success) {
          // Refresh data to show new activity
          await refreshData();
        }
        
        return success;
      } else {
        // For mock data, just log the activity
        print('$_serviceName: Activity tracked (mock mode): $name');
        return true;
      }
    } catch (e) {
      print('$_serviceName: Error tracking activity: $e');
      return false;
    }
  }

  /// Unlock achievement (for real data)
  Future<bool> unlockAchievement({
    required String achievementId,
    required String achievementName,
    required String description,
    required int points,
    required String category,
  }) async {
    try {
      if (_isPremium && _dataSource == 'real') {
        // Use real service to unlock achievement
        final success = await UserRewardsService.unlockAchievement(
          achievementId: achievementId,
          achievementName: achievementName,
          description: description,
          points: points,
          category: category,
        );
        
        if (success) {
          // Refresh data to show new achievement
          await refreshData();
        }
        
        return success;
      } else {
        // For mock data, just log the achievement
        print('$_serviceName: Achievement unlocked (mock mode): $achievementName');
        return true;
      }
    } catch (e) {
      print('$_serviceName: Error unlocking achievement: $e');
      return false;
    }
  }

  /// Redeem reward (for real data)
  Future<bool> redeemReward({
    required String rewardId,
    required String rewardName,
    required int points,
  }) async {
    try {
      if (_isPremium && _dataSource == 'real') {
        // Use real service to redeem reward
        final success = await UserRewardsService.redeemReward(
          rewardId: rewardId,
          rewardName: rewardName,
          points: points,
        );
        
        if (success) {
          // Refresh data to show updated rewards
          await refreshData();
        }
        
        return success;
      } else {
        // For mock data, just log the redemption
        print('$_serviceName: Reward redeemed (mock mode): $rewardName');
        return true;
      }
    } catch (e) {
      print('$_serviceName: Error redeeming reward: $e');
      return false;
    }
  }

  /// Dispose resources
  @override
  void dispose() {
    _dataSubscription?.cancel();
    _dataSourceSubscription?.cancel();
    // No need to cancel ValueNotifier listener
    super.dispose();
  }
}
