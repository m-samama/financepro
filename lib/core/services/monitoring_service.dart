import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for monitoring system performance and costs
/// Tracks metrics, alerts, and provides insights
class MonitoringService {
  static const String _serviceName = 'MonitoringService';
  
  // SharedPreferences keys
  static const String _lastMetricsCheckKey = 'last_metrics_check';
  static const String _metricsEnabledKey = 'metrics_enabled';
  static const String _alertThresholdsKey = 'alert_thresholds';
  
  static final MonitoringService _instance = MonitoringService._internal();
  factory MonitoringService() => _instance;
  MonitoringService._internal();
  
  static MonitoringService get instance => _instance;
  
  StreamController<Map<String, dynamic>>? _metricsController;
  StreamController<Map<String, dynamic>>? _alertController;
  Timer? _metricsTimer;
  bool _metricsEnabled = true;
  Map<String, dynamic> _alertThresholds = {};
  
  /// Initialize the monitoring service
  Future<void> initialize() async {
    try {
      print('$_serviceName: 🔧 Initializing monitoring service...');
      
      // Initialize controllers
      _metricsController = StreamController<Map<String, dynamic>>.broadcast();
      _alertController = StreamController<Map<String, dynamic>>.broadcast();
      
      // Load settings
      await _loadSettings();
      
      // Start metrics collection
      if (_metricsEnabled) {
        _startMetricsCollection();
      }
      
      print('$_serviceName: ✅ Monitoring service initialized');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to initialize: $e');
      rethrow;
    }
  }
  
  /// Load monitoring settings
  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _metricsEnabled = prefs.getBool(_metricsEnabledKey) ?? true;
      
      final thresholdsJson = prefs.getString(_alertThresholdsKey);
      if (thresholdsJson != null) {
        _alertThresholds = jsonDecode(thresholdsJson);
      } else {
        // Set default thresholds
        _alertThresholds = {
          'firestore_reads': 1000,
          'firestore_writes': 500,
          'function_invocations': 100,
          'function_errors': 10,
          'response_time_ms': 5000,
          'cost_daily_usd': 10.0,
        };
      }
      
      print('$_serviceName: 📊 Monitoring settings loaded');
      print('$_serviceName: Metrics enabled: $_metricsEnabled');
      print('$_serviceName: Alert thresholds: $_alertThresholds');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to load settings: $e');
    }
  }
  
  /// Start metrics collection
  void _startMetricsCollection() {
    // Collect metrics every 5 minutes
    _metricsTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      _collectMetrics();
    });
    
    // Initial collection
    _collectMetrics();
  }
  
  /// Collect system metrics
  Future<void> _collectMetrics() async {
    try {
      print('$_serviceName: 📊 Collecting system metrics...');
      
      final metrics = <String, dynamic>{};
      
      // Get Firestore metrics
      final firestoreMetrics = await _getFirestoreMetrics();
      metrics.addAll(firestoreMetrics);
      
      // Get function metrics
      final functionMetrics = await _getFunctionMetrics();
      metrics.addAll(functionMetrics);
      
      // Get cost metrics
      final costMetrics = await _getCostMetrics();
      metrics.addAll(costMetrics);
      
      // Get performance metrics
      final performanceMetrics = await _getPerformanceMetrics();
      metrics.addAll(performanceMetrics);
      
      // Add timestamp
      metrics['timestamp'] = DateTime.now().toIso8601String();
      metrics['service'] = 'monitoring';
      
      // Store metrics
      await _storeMetrics(metrics);
      
      // Check for alerts
      await _checkAlerts(metrics);
      
      // Notify listeners
      _metricsController?.add(metrics);
      
      print('$_serviceName: ✅ Metrics collected successfully');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to collect metrics: $e');
    }
  }
  
  /// Get Firestore metrics
  Future<Map<String, dynamic>> _getFirestoreMetrics() async {
    try {
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('getFirestoreMetrics');
      
      final result = await callable.call();
      
      if (result.data['success'] == true) {
        return {
          'firestore_reads': result.data['data']['reads'] ?? 0,
          'firestore_writes': result.data['data']['writes'] ?? 0,
          'firestore_deletes': result.data['data']['deletes'] ?? 0,
          'firestore_listens': result.data['data']['listens'] ?? 0,
        };
      }
      
      return {};
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to get Firestore metrics: $e');
      return {};
    }
  }
  
  /// Get function metrics
  Future<Map<String, dynamic>> _getFunctionMetrics() async {
    try {
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('getFunctionMetrics');
      
      final result = await callable.call();
      
      if (result.data['success'] == true) {
        return {
          'function_invocations': result.data['data']['invocations'] ?? 0,
          'function_errors': result.data['data']['errors'] ?? 0,
          'function_duration_ms': result.data['data']['duration'] ?? 0,
          'function_memory_mb': result.data['data']['memory'] ?? 0,
        };
      }
      
      return {};
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to get function metrics: $e');
      return {};
    }
  }
  
  /// Get cost metrics
  Future<Map<String, dynamic>> _getCostMetrics() async {
    try {
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('getCostMetrics');
      
      final result = await callable.call();
      
      if (result.data['success'] == true) {
        return {
          'cost_daily_usd': result.data['data']['daily'] ?? 0.0,
          'cost_monthly_usd': result.data['data']['monthly'] ?? 0.0,
          'cost_firestore_usd': result.data['data']['firestore'] ?? 0.0,
          'cost_functions_usd': result.data['data']['functions'] ?? 0.0,
          'cost_storage_usd': result.data['data']['storage'] ?? 0.0,
        };
      }
      
      return {};
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to get cost metrics: $e');
      return {};
    }
  }
  
  /// Get performance metrics
  Future<Map<String, dynamic>> _getPerformanceMetrics() async {
    try {
      final startTime = DateTime.now();
      
      // Test Firestore read performance
      final firestoreStart = DateTime.now();
      await FirebaseFirestore.instance.collection('global_config').doc('version').get();
      final firestoreDuration = DateTime.now().difference(firestoreStart).inMilliseconds;
      
      // Test function call performance
      final functionStart = DateTime.now();
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('getCurrentVersion');
      await callable.call();
      final functionDuration = DateTime.now().difference(functionStart).inMilliseconds;
      
      return {
        'response_time_ms': DateTime.now().difference(startTime).inMilliseconds,
        'firestore_response_ms': firestoreDuration,
        'function_response_ms': functionDuration,
        'memory_usage_mb': _getMemoryUsage(),
      };
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to get performance metrics: $e');
      return {};
    }
  }
  
  /// Get memory usage (approximate)
  double _getMemoryUsage() {
    // This is a simplified memory usage calculation
    // In a real implementation, you'd use platform-specific APIs
    return 50.0; // Placeholder
  }
  
  /// Store metrics in Firestore
  Future<void> _storeMetrics(Map<String, dynamic> metrics) async {
    try {
      await FirebaseFirestore.instance
          .collection('monitoring_metrics')
          .add(metrics);
      
      print('$_serviceName: 📊 Metrics stored in Firestore');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to store metrics: $e');
    }
  }
  
  /// Check for alerts
  Future<void> _checkAlerts(Map<String, dynamic> metrics) async {
    try {
      final alerts = <String, dynamic>{};
      
      // Check Firestore reads
      final reads = metrics['firestore_reads'] ?? 0;
      if (reads > (_alertThresholds['firestore_reads'] ?? 1000)) {
        alerts['firestore_reads'] = {
          'type': 'warning',
          'message': 'High Firestore read count: $reads',
          'threshold': _alertThresholds['firestore_reads'],
          'current': reads,
        };
      }
      
      // Check Firestore writes
      final writes = metrics['firestore_writes'] ?? 0;
      if (writes > (_alertThresholds['firestore_writes'] ?? 500)) {
        alerts['firestore_writes'] = {
          'type': 'warning',
          'message': 'High Firestore write count: $writes',
          'threshold': _alertThresholds['firestore_writes'],
          'current': writes,
        };
      }
      
      // Check function errors
      final errors = metrics['function_errors'] ?? 0;
      if (errors > (_alertThresholds['function_errors'] ?? 10)) {
        alerts['function_errors'] = {
          'type': 'error',
          'message': 'High function error count: $errors',
          'threshold': _alertThresholds['function_errors'],
          'current': errors,
        };
      }
      
      // Check response time
      final responseTime = metrics['response_time_ms'] ?? 0;
      if (responseTime > (_alertThresholds['response_time_ms'] ?? 5000)) {
        alerts['response_time'] = {
          'type': 'warning',
          'message': 'Slow response time: ${responseTime}ms',
          'threshold': _alertThresholds['response_time_ms'],
          'current': responseTime,
        };
      }
      
      // Check daily cost
      final dailyCost = metrics['cost_daily_usd'] ?? 0.0;
      if (dailyCost > (_alertThresholds['cost_daily_usd'] ?? 10.0)) {
        alerts['cost_daily'] = {
          'type': 'critical',
          'message': 'High daily cost: \$${dailyCost.toStringAsFixed(2)}',
          'threshold': _alertThresholds['cost_daily_usd'],
          'current': dailyCost,
        };
      }
      
      // Send alerts if any
      if (alerts.isNotEmpty) {
        await _sendAlerts(alerts);
        _alertController?.add(alerts);
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to check alerts: $e');
    }
  }
  
  /// Send alerts
  Future<void> _sendAlerts(Map<String, dynamic> alerts) async {
    try {
      print('$_serviceName: 🚨 Sending alerts: ${alerts.keys.join(', ')}');
      
      // Store alerts in Firestore
      await FirebaseFirestore.instance
          .collection('monitoring_alerts')
          .add({
        'alerts': alerts,
        'timestamp': FieldValue.serverTimestamp(),
        'severity': _getMaxSeverity(alerts),
      });
      
      // Send to admin notification system
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('sendAdminAlert');
      await callable.call({
        'alerts': alerts,
        'timestamp': DateTime.now().toIso8601String(),
      });
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to send alerts: $e');
    }
  }
  
  /// Get maximum severity from alerts
  String _getMaxSeverity(Map<String, dynamic> alerts) {
    if (alerts.values.any((alert) => alert['type'] == 'critical')) return 'critical';
    if (alerts.values.any((alert) => alert['type'] == 'error')) return 'error';
    if (alerts.values.any((alert) => alert['type'] == 'warning')) return 'warning';
    return 'info';
  }
  
  /// Set alert thresholds
  Future<void> setAlertThresholds(Map<String, dynamic> thresholds) async {
    try {
      _alertThresholds = {..._alertThresholds, ...thresholds};
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_alertThresholdsKey, jsonEncode(_alertThresholds));
      
      print('$_serviceName: 📊 Alert thresholds updated: $thresholds');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to set alert thresholds: $e');
    }
  }
  
  /// Enable/disable metrics collection
  Future<void> setMetricsEnabled(bool enabled) async {
    try {
      _metricsEnabled = enabled;
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_metricsEnabledKey, enabled);
      
      if (enabled) {
        _startMetricsCollection();
      } else {
        _metricsTimer?.cancel();
        _metricsTimer = null;
      }
      
      print('$_serviceName: 📊 Metrics collection ${enabled ? 'enabled' : 'disabled'}');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to set metrics preference: $e');
    }
  }
  
  /// Get current metrics
  Map<String, dynamic> get currentMetrics => _alertThresholds;
  
  /// Check if metrics are enabled
  bool get metricsEnabled => _metricsEnabled;
  
  /// Stream of metrics
  Stream<Map<String, dynamic>> get metricsStream {
    return _metricsController?.stream ?? Stream.empty();
  }
  
  /// Stream of alerts
  Stream<Map<String, dynamic>> get alertStream {
    return _alertController?.stream ?? Stream.empty();
  }
  
  /// Get alert thresholds
  Map<String, dynamic> get alertThresholds => Map.from(_alertThresholds);
  
  /// Dispose resources
  void dispose() {
    _metricsTimer?.cancel();
    _metricsTimer = null;
    _metricsController?.close();
    _metricsController = null;
    _alertController?.close();
    _alertController = null;
  }
}

