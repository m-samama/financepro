import 'dart:async';
import '../../core/app_export.dart';
import 'global_rewards_service.dart';

/// Enhanced data provider that switches between mock and real data based on premium status
/// Includes caching, state management, and better error handling
class RewardsDataProvider {
  static const String _serviceName = 'RewardsDataProvider';
  
  // Singleton instance
  static final RewardsDataProvider _instance = RewardsDataProvider._internal();
  factory RewardsDataProvider() => _instance;
  RewardsDataProvider._internal();

  // Cache for data
  RewardsData? _cachedData;
  DateTime? _lastCacheTime;
  static const Duration _cacheValidDuration = Duration(minutes: 5);

  // Stream controllers for real-time updates
  final StreamController<RewardsData> _dataStreamController = StreamController<RewardsData>.broadcast();
  final StreamController<String> _dataSourceStreamController = StreamController<String>.broadcast();

  // Current data source tracking
  String _currentDataSource = 'mock';
  bool _isLoading = false;
  String? _lastError;

  /// Get the singleton instance
  static RewardsDataProvider get instance => _instance;

  /// Stream of rewards data updates
  Stream<RewardsData> get dataStream => _dataStreamController.stream;

  /// Stream of data source changes
  Stream<String> get dataSourceStream => _dataSourceStreamController.stream;

  /// Current data source (mock/real)
  String get currentDataSource => _currentDataSource;

  /// Loading state
  bool get isLoading => _isLoading;

  /// Last error message
  String? get lastError => _lastError;

  /// Check if cached data is still valid
  bool get _isCacheValid {
    if (_cachedData == null || _lastCacheTime == null) return false;
    return DateTime.now().difference(_lastCacheTime!) < _cacheValidDuration;
  }

  /// Get rewards data based on user's premium status with enhanced logic
  Future<RewardsData> getRewardsData(bool isPremium) async {
    try {
      _setLoading(true);
      _clearError();

      // Determine data source
      final newDataSource = await _determineDataSource(isPremium);
      _updateDataSource(newDataSource);

      // Check cache first
      if (_isCacheValid && _currentDataSource == newDataSource) {
        print('$_serviceName: Returning cached data (${_currentDataSource})');
        _setLoading(false);
        return _cachedData!;
      }

      // Get fresh data
      var freshData = await _fetchData(newDataSource);

      // Merge global (non user-specific) activities for everyone
      try {
        final globalActivities = GlobalRewardsService.getDefaultGlobalActivities();
        final existingIds = freshData.recentActivities.map((a) => a.id).toSet();
        final merged = [
          ...globalActivities.where((a) => !existingIds.contains(a.id)),
          ...freshData.recentActivities,
        ];
        freshData = freshData.copyWith(recentActivities: merged, lastUpdated: DateTime.now());
      } catch (_) {
        // If anything goes wrong merging globals, proceed with freshData unchanged
      }

      // Remove seeded welcome activity that has no URL and should not be shown
      try {
        final filtered = freshData.recentActivities
            .where((a) => a.id != 'welcome_activity')
            .toList(growable: false);
        if (filtered.length != freshData.recentActivities.length) {
          freshData = freshData.copyWith(
            recentActivities: filtered,
            lastUpdated: DateTime.now(),
          );
        }
      } catch (_) {}
      
      // Cache the data
      _cacheData(freshData);
      
      // Emit to stream
      _dataStreamController.add(freshData);
      
      _setLoading(false);
      return freshData;

    } catch (e) {
      _setError('Error getting rewards data: $e');
      _setLoading(false);
      
      // Return cached data if available, otherwise fallback to mock
      if (_cachedData != null) {
        print('$_serviceName: Returning cached data due to error');
        return _cachedData!;
      } else {
        print('$_serviceName: Falling back to mock data due to error');
        return _getMockData();
      }
    }
  }

  /// Determine the appropriate data source
  Future<String> _determineDataSource(bool isPremium) async {
    print('$_serviceName: _determineDataSource called with isPremium: $isPremium');
    
    if (isPremium) {
      print('$_serviceName: User is premium, checking service availability...');
      // Check if user service is actually available
      final isServiceAvailable = await UserRewardsService.isServiceAvailable;
      print('$_serviceName: Service available check result: $isServiceAvailable');
      
      if (isServiceAvailable) {
        print('$_serviceName: ✅ Premium user + service available → returning REAL data source');
        return 'real';
      } else {
        print('$_serviceName: ⚠️ Premium user but service not available → falling back to MOCK data');
        return 'mock';
      }
    } else {
      print('$_serviceName: ❌ User is not premium → returning MOCK data source');
      return 'mock';
    }
  }

  /// Update data source and notify listeners
  void _updateDataSource(String newDataSource) {
    print('$_serviceName: _updateDataSource called with newDataSource: $newDataSource (current: $_currentDataSource)');
    
    if (_currentDataSource != newDataSource) {
      print('$_serviceName: 🔄 Data source changing from "$_currentDataSource" to "$newDataSource"');
      
      // Clear cache when switching from mock to real data
      if (_currentDataSource == 'mock' && newDataSource == 'real') {
        print('$_serviceName: 🧹 Switching from mock to real data - clearing cache');
        _cachedData = null;
        _lastCacheTime = null;
      }
      
      _currentDataSource = newDataSource;
      _dataSourceStreamController.add(newDataSource);
      print('$_serviceName: ✅ Data source updated and stream notified');
    } else {
      print('$_serviceName: ℹ️ Data source unchanged, no update needed');
    }
  }

  /// Fetch data from the specified source
  Future<RewardsData> _fetchData(String source) async {
    switch (source) {
      case 'real':
        return await _getRealUserData();
      case 'mock':
        return _getMockData();
      default:
        throw Exception('Unknown data source: $source');
    }
  }

  /// Get mock data for demonstration purposes
  RewardsData _getMockData() {
    return MockRewardsService.getMockRewardsData();
  }

  /// Get real user data from Firestore
  Future<RewardsData> _getRealUserData() async {
    try {
      // Check if user service is available
      final isServiceAvailable = await UserRewardsService.isServiceAvailable;
      if (!isServiceAvailable) {
        throw Exception('User service not available');
      }

      // Get real user data
      final userData = await UserRewardsService.getUserRewardsData();
      
      if (userData != null) {
        print('$_serviceName: Successfully retrieved real user data');
        return userData;
      } else {
        throw Exception('No real user data found');
      }

    } catch (e) {
      print('$_serviceName: Error getting real user data: $e');
      rethrow;
    }
  }

  /// Cache data with timestamp
  void _cacheData(RewardsData data) {
    _cachedData = data;
    _lastCacheTime = DateTime.now();
    print('$_serviceName: Data cached successfully');
  }

  /// Set loading state
  void _setLoading(bool loading) {
    _isLoading = loading;
  }

  /// Set error message
  void _setError(String error) {
    _lastError = error;
    print('$_serviceName: Error set: $error');
  }

  /// Clear error message
  void _clearError() {
    _lastError = null;
  }

  /// Clear cache when premium status changes (to force fresh data source determination)
  void clearCacheOnPremiumChange() {
    print('$_serviceName: 🧹 Clearing cache due to premium status change');
    _cachedData = null;
    _lastCacheTime = null;
    print('$_serviceName: ✅ Cache cleared successfully');
  }

  /// Get rewards data as a Map (for backward compatibility with existing UI)
  Future<Map<String, dynamic>> getRewardsDataMap(bool isPremium) async {
    try {
      final rewardsData = await getRewardsData(isPremium);
      
      return {
        "totalPoints": rewardsData.totalPoints,
        "premiumStatus": rewardsData.premiumStatus,
        "achievements": rewardsData.achievements.map((a) => a.toMap()).toList(),
        "availableRewards": rewardsData.availableRewards.map((r) => r.toMap()).toList(),
        "recentActivities": rewardsData.recentActivities.map((a) => a.toMap()).toList(),
        "lastUpdated": rewardsData.lastUpdated.toIso8601String(),
        "dataSource": _currentDataSource,
        "isLoading": _isLoading,
        "lastError": _lastError,
      };

    } catch (e) {
      print('$_serviceName: Error converting to map: $e');
      // Return mock data as fallback
      return MockRewardsService.getMockDataMap();
    }
  }

  /// Get only achievements data
  Future<List<Achievement>> getAchievements(bool isPremium) async {
    try {
      final data = await getRewardsData(isPremium);
      return data.achievements;
    } catch (e) {
      print('$_serviceName: Error getting achievements: $e');
      return MockRewardsService.getMockAchievements();
    }
  }

  /// Get only rewards data
  Future<List<Reward>> getRewards(bool isPremium) async {
    try {
      final data = await getRewardsData(isPremium);
      return data.availableRewards;
    } catch (e) {
      print('$_serviceName: Error getting rewards: $e');
      return MockRewardsService.getMockRewards();
    }
  }

  /// Get only activities data
  Future<List<Activity>> getActivities(bool isPremium) async {
    try {
      final data = await getRewardsData(isPremium);
      return data.recentActivities;
    } catch (e) {
      print('$_serviceName: Error getting activities: $e');
      return MockRewardsService.getMockActivities();
    }
  }

  /// Get total points
  Future<int> getTotalPoints(bool isPremium) async {
    try {
      final data = await getRewardsData(isPremium);
      return data.totalPoints;
    } catch (e) {
      print('$_serviceName: Error getting total points: $e');
      return MockRewardsService.calculateMockTotalPoints();
    }
  }

  /// Force refresh data (bypasses cache)
  Future<RewardsData> forceRefreshData(bool isPremium) async {
    print('$_serviceName: Force refreshing data...');
    
    // Clear cache
    _cachedData = null;
    _lastCacheTime = null;
    
    // Get fresh data
    return await getRewardsData(isPremium);
  }

  /// Clear cache
  void clearCache() {
    _cachedData = null;
    _lastCacheTime = null;
    print('$_serviceName: Cache cleared');
  }

  /// Get data with custom fallback strategy
  Future<RewardsData> getRewardsDataWithFallback({
    required bool isPremium,
    bool allowMockFallback = true,
    Duration? timeout,
    bool bypassCache = false,
  }) async {
    try {
      if (bypassCache) {
        clearCache();
      }

      if (timeout != null) {
        return await getRewardsData(isPremium).timeout(timeout);
      } else {
        return await getRewardsData(isPremium);
      }
    } catch (e) {
      if (allowMockFallback) {
        print('$_serviceName: Using mock data as fallback due to error: $e');
        return _getMockData();
      } else {
        rethrow;
      }
    }
  }

  /// Get service status information
  Map<String, dynamic> getServiceStatus() {
    return {
      "mockServiceAvailable": MockRewardsService.isMockDataAvailable,
      "userServiceAvailable": UserRewardsService.isServiceAvailable,
      "mockServiceInfo": MockRewardsService.serviceInfo,
      "userServiceInfo": UserRewardsService.serviceInfo,
      "providerInfo": "$_serviceName - Enhanced data provider with caching and state management",
      "currentDataSource": _currentDataSource,
      "isLoading": _isLoading,
      "lastError": _lastError,
      "cacheValid": _isCacheValid,
      "lastCacheTime": _lastCacheTime?.toIso8601String(),
      "cachedDataExists": _cachedData != null,
    };
  }

  /// Dispose resources
  void dispose() {
    _dataStreamController.close();
    _dataSourceStreamController.close();
    clearCache();
  }

  /// Get data source info for UI display
  String getDataSourceInfo() {
    if (_isLoading) return 'Loading...';
    if (_lastError != null) return 'Error: Using fallback data';
    return _currentDataSource == 'real' ? 'Live Data' : 'Demo Data';
  }

  /// Check if data is stale and needs refresh
  bool get needsRefresh {
    if (_cachedData == null || _lastCacheTime == null) return true;
    return DateTime.now().difference(_lastCacheTime!) > _cacheValidDuration;
  }

  /// Get cache age
  Duration? get cacheAge {
    if (_lastCacheTime == null) return null;
    return DateTime.now().difference(_lastCacheTime!);
  }
}
