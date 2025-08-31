import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_export.dart';
import '../presentation/common/premium_upgrade_dialog.dart';
import '../presentation/common/login_required_dialog.dart';

/// Centralized service for handling premium upgrade flows with authentication validation
/// This service ensures secure, consistent premium upgrade experiences across the app
class PremiumUpgradeService {
  static const String _serviceName = 'PremiumUpgradeService';
  static const Duration _authCheckTimeout = Duration(seconds: 5);
  static const Duration _debounceDelay = Duration(milliseconds: 500);
  
  // Private constructor to enforce singleton pattern
  PremiumUpgradeService._();
  
  // Singleton instance
  static final PremiumUpgradeService _instance = PremiumUpgradeService._();
  static PremiumUpgradeService get instance => _instance;
  
  // Debouncing mechanism
  static DateTime? _lastUpgradeAttempt;
  static bool _isProcessingUpgrade = false;
  
  // Circuit breaker pattern for robust error handling
  static int _failureCount = 0;
  static DateTime? _lastFailureTime;
  static bool _isCircuitOpen = false;
  static const int _maxFailures = 3;
  static const Duration _circuitBreakerTimeout = Duration(minutes: 5);

  /// Check if user can upgrade to premium (authenticated and valid session)
  /// Returns true if user is authenticated and session is valid
  static Future<bool> canUpgrade() async {
    final stopwatch = Stopwatch()..start();
    final startTime = DateTime.now();
    
    try {
      debugPrint('[$_serviceName] 🔍 Checking if user can upgrade...');
      
      // Check authentication status with timeout
      final authResult = await _checkAuthenticationWithTimeout();
      
      stopwatch.stop();
      final duration = stopwatch.elapsedMilliseconds;
      
      // Track performance metrics
      _trackPerformanceMetrics('auth_check', duration, startTime, success: true);
      
      if (authResult.isAuthenticated) {
        debugPrint('[$_serviceName] ✅ User authenticated - can proceed with upgrade (${duration}ms)');
        return true;
      } else {
        debugPrint('[$_serviceName] ❌ User not authenticated - upgrade blocked (${duration}ms)');
        return false;
      }
    } catch (e) {
      stopwatch.stop();
      final duration = stopwatch.elapsedMilliseconds;
      
      // Track performance metrics for failure
      _trackPerformanceMetrics('auth_check', duration, startTime, success: false, error: e.toString());
      
      debugPrint('[$_serviceName] ⚠️ Error checking upgrade eligibility: $e (${duration}ms)');
      // Fail safe - block upgrade on error
      return false;
    }
  }

  /// Initiate premium upgrade flow with proper authentication validation
  /// This is the main entry point for all premium upgrade flows in the app
  static Future<void> initiateUpgrade(BuildContext context, {String? returnRoute}) async {
    try {
      // Check circuit breaker first
      if (_isCircuitOpen) {
        if (_shouldResetCircuit()) {
          _resetCircuit();
        } else {
          debugPrint('[$_serviceName] ⚠️ Circuit breaker is open - upgrade blocked');
          _trackUpgradeAttempt('upgrade_blocked_circuit_breaker');
          _showCircuitBreakerDialog(context);
          return;
        }
      }
      
      // Check debouncing - prevent rapid taps
      if (_isProcessingUpgrade) {
        debugPrint('[$_serviceName] ⚠️ Upgrade already in progress - ignoring duplicate request');
        _trackUpgradeAttempt('upgrade_blocked_duplicate');
        return;
      }
      
      final now = DateTime.now();
      if (_lastUpgradeAttempt != null && 
          now.difference(_lastUpgradeAttempt!) < _debounceDelay) {
        debugPrint('[$_serviceName] ⚠️ Upgrade attempt too soon - debouncing (${_debounceDelay.inMilliseconds}ms)');
        _trackUpgradeAttempt('upgrade_blocked_debounce');
        return;
      }
      
      // Set processing flag and timestamp
      _isProcessingUpgrade = true;
      _lastUpgradeAttempt = now;
      
      debugPrint('[$_serviceName] 🚀 Initiating premium upgrade flow...');
      debugPrint('[$_serviceName] 📍 Return route: $returnRoute');
      
      // Show loading indicator
      _showLoadingDialog(context);
      
      // Check if user can upgrade with timeout
      final canProceed = await canUpgrade();
      
      // Hide loading indicator
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      
      if (canProceed) {
        debugPrint('[$_serviceName] ✅ Auth check passed - showing premium upgrade dialog');
        _trackUpgradeAttempt('upgrade_auth_success', success: true);
        
        // Reset failure count on success
        _resetFailureCount();
        
        // Show success feedback
        _showSuccessFeedback(context);
        
        await showPremiumUpgradeDialog(context, returnRoute: returnRoute);
      } else {
        debugPrint('[$_serviceName] ❌ Auth check failed - showing login required dialog');
        _trackUpgradeAttempt('upgrade_auth_failed', success: false);
        await showLoginRequiredDialog(context, returnRoute: returnRoute);
      }
    } catch (e) {
      debugPrint('[$_serviceName] 💥 Error in upgrade flow: $e');
      _trackUpgradeAttempt('upgrade_error', error: e.toString());
      
      // Increment failure count and check circuit breaker
      _incrementFailureCount();
      
      // Hide loading indicator if it's still showing
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      
      // Show error dialog to user
      _showErrorDialog(context, 'Unable to start upgrade process. Please try again.');
    } finally {
      // Always reset processing flag
      _isProcessingUpgrade = false;
      debugPrint('[$_serviceName] 🔓 Upgrade processing complete - flag reset');
    }
  }

  /// Check authentication status with timeout protection
  /// Prevents hanging on slow auth service calls
  static Future<AuthCheckResult> _checkAuthenticationWithTimeout() async {
    try {
      // Use timeout to prevent hanging
      final authResult = await _performAuthCheck().timeout(
        _authCheckTimeout,
        onTimeout: () {
          debugPrint('[$_serviceName] ⏰ Auth check timed out after ${_authCheckTimeout.inSeconds}s');
          throw TimeoutException('Authentication check timed out', _authCheckTimeout);
        },
      );
      
      return authResult;
    } catch (e) {
      debugPrint('[$_serviceName] ⚠️ Auth check failed: $e');
      return AuthCheckResult(
        isAuthenticated: false,
        error: e.toString(),
        sessionValid: false,
      );
    }
  }

  /// Perform the actual authentication check
  /// Validates user session and authentication status
  static Future<AuthCheckResult> _performAuthCheck() async {
    try {
      debugPrint('[$_serviceName] 🔐 Performing authentication check...');
      
      // Get current user from auth service
      final userData = await AuthService.getCurrentUser();
      
      if (userData == null) {
        debugPrint('[$_serviceName] 👤 No user data found - not authenticated');
        return AuthCheckResult(
          isAuthenticated: false,
          error: 'No user data found',
          sessionValid: false,
        );
      }

      // Validate user ID
      final userId = userData['id'] as String?;
      if (userId == null || userId.isEmpty) {
        debugPrint('[$_serviceName] 🆔 Invalid user ID - authentication incomplete');
        return AuthCheckResult(
          isAuthenticated: false,
          error: 'Invalid user ID',
          sessionValid: false,
        );
      }

      // Check if user session is still valid (basic validation)
      final isSessionValid = await _validateUserSession(userId);
      
      if (isSessionValid) {
        debugPrint('[$_serviceName] ✅ User authenticated and session valid - ID: $userId');
        return AuthCheckResult(
          isAuthenticated: true,
          userId: userId,
          sessionValid: true,
        );
      } else {
        debugPrint('[$_serviceName] ⚠️ User session expired or invalid - ID: $userId');
        return AuthCheckResult(
          isAuthenticated: false,
          userId: userId,
          error: 'Session expired or invalid',
          sessionValid: false,
        );
      }
    } catch (e) {
      debugPrint('[$_serviceName] 💥 Error during auth check: $e');
      return AuthCheckResult(
        isAuthenticated: false,
        error: e.toString(),
        sessionValid: false,
      );
    }
  }

  /// Validate that user session is still active
  /// Basic validation - can be enhanced with more sophisticated checks
  static Future<bool> _validateUserSession(String userId) async {
    try {
      // For now, we'll do a basic validation
      // In the future, this could check:
      // - Session expiry timestamps
      // - Token validity
      // - Server-side session status
      
      // Check if user document exists in Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      
      if (userDoc.exists) {
        debugPrint('[$_serviceName] ✅ User document exists - session appears valid');
        return true;
      } else {
        debugPrint('[$_serviceName] ❌ User document not found - session invalid');
        return false;
      }
    } catch (e) {
      debugPrint('[$_serviceName] ⚠️ Error validating user session: $e');
      // Fail safe - assume session is invalid on error
      return false;
    }
  }

  /// Show loading dialog during authentication check
  static void _showLoadingDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false, // Prevent back button from closing
        child: Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Animated loading indicator with pulse effect
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.amber),
                      strokeWidth: 3,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Checking authentication...',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Please wait while we verify your account',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Show error dialog when upgrade flow fails
  static void _showErrorDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red, size: 24),
            SizedBox(width: 12),
            Text(
              'Upgrade Error',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 16),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Try again in a few moments. If the problem persists, please check your internet connection.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.blue[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Try Again',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Check if circuit breaker should reset
  static bool _shouldResetCircuit() {
    if (_lastFailureTime == null) return false;
    return DateTime.now().difference(_lastFailureTime!) > _circuitBreakerTimeout;
  }

  /// Reset circuit breaker
  static void _resetCircuit() {
    _isCircuitOpen = false;
    _failureCount = 0;
    _lastFailureTime = null;
    debugPrint('[$_serviceName] 🔓 Circuit breaker reset');
  }

  /// Increment failure count and check circuit breaker
  static void _incrementFailureCount() {
    _failureCount++;
    _lastFailureTime = DateTime.now();
    
    if (_failureCount >= _maxFailures) {
      _isCircuitOpen = true;
      debugPrint('[$_serviceName] ⚠️ Circuit breaker opened after $_failureCount failures');
      _trackUpgradeAttempt('circuit_breaker_opened', metadata: {'failure_count': _failureCount});
    }
  }

  /// Reset failure count on success
  static void _resetFailureCount() {
    _failureCount = 0;
    debugPrint('[$_serviceName] ✅ Failure count reset on success');
  }

  /// Show circuit breaker dialog
  static void _showCircuitBreakerDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber, color: Colors.orange, size: 24),
            SizedBox(width: 12),
            Text(
              'Service Temporarily Unavailable',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'We\'re experiencing temporary issues with the upgrade service. Please try again in a few minutes.',
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 16),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.orange, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This is a temporary protective measure. The service will automatically resume shortly.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.orange[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Show success feedback when auth check passes
  static void _showSuccessFeedback(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Authentication successful! Opening upgrade options...',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// Track upgrade attempt for analytics with comprehensive logging
  static void _trackUpgradeAttempt(String action, {String? error, bool? success, Map<String, dynamic>? metadata}) {
    final timestamp = DateTime.now().toIso8601String();
    final sessionId = _generateSessionId();
    
    // Structured logging for production monitoring
    final logData = {
      'timestamp': timestamp,
      'sessionId': sessionId,
      'action': action,
      'service': _serviceName,
      'error': error,
      'success': success,
      'metadata': metadata ?? {},
      'platform': _getPlatformInfo(),
      'version': _getAppVersion(),
    };
    
    // Console logging for development
    debugPrint('[$_serviceName] 📊 Analytics: $action at $timestamp');
    if (error != null) debugPrint('[$_serviceName] 📊 Error: $error');
    if (success != null) debugPrint('[$_serviceName] 📊 Success: $success');
    if (metadata != null) debugPrint('[$_serviceName] 📊 Metadata: $metadata');
    
    // Production logging (structured)
    _logToProduction(logData);
    
    // TODO: Integrate with your analytics service (Firebase Analytics, etc.)
    // Example: FirebaseAnalytics.instance.logEvent(name: 'premium_upgrade_attempt', parameters: logData);
  }

  /// Generate unique session ID for tracking
  static String _generateSessionId() {
    return DateTime.now().millisecondsSinceEpoch.toString() + 
           (1000 + (DateTime.now().microsecond % 1000)).toString();
  }

  /// Get platform information for debugging
  static String _getPlatformInfo() {
    try {
      // This would be replaced with actual platform detection in production
      return 'Flutter Web'; // Placeholder - use actual platform detection
    } catch (e) {
      return 'Unknown';
    }
  }

  /// Get app version for debugging
  static String _getAppVersion() {
    try {
      // This would be replaced with actual version detection in production
      return '1.0.0'; // Placeholder - use actual version detection
    } catch (e) {
      return 'Unknown';
    }
  }

  /// Log to production monitoring system
  static void _logToProduction(Map<String, dynamic> logData) {
    try {
      // TODO: Replace with your production logging service
      // Examples: Sentry, LogRocket, Firebase Crashlytics, etc.
      
      // For now, we'll use structured console logging
      final jsonString = _mapToJsonString(logData);
      debugPrint('[$_serviceName] 🔍 Production Log: $jsonString');
      
      // TODO: Send to your logging service
      // await LoggingService.log('premium_upgrade', logData);
      
    } catch (e) {
      debugPrint('[$_serviceName] ⚠️ Failed to log to production: $e');
    }
  }

  /// Track performance metrics for monitoring
  static void _trackPerformanceMetrics(String operation, int durationMs, DateTime startTime, {bool? success, String? error}) {
    final metrics = {
      'operation': operation,
      'duration_ms': durationMs,
      'start_time': startTime.toIso8601String(),
      'success': success,
      'error': error,
      'performance_category': _categorizePerformance(durationMs),
    };
    
    _trackUpgradeAttempt('performance_metrics', metadata: metrics);
    
    // Log slow operations for investigation
    if (durationMs > 1000) {
      debugPrint('[$_serviceName] 🐌 Slow operation detected: $operation took ${durationMs}ms');
    }
  }

  /// Categorize performance based on duration
  static String _categorizePerformance(int durationMs) {
    if (durationMs < 100) return 'excellent';
    if (durationMs < 500) return 'good';
    if (durationMs < 1000) return 'acceptable';
    if (durationMs < 3000) return 'slow';
    return 'very_slow';
  }

  /// Convert map to JSON string for logging
  static String _mapToJsonString(Map<String, dynamic> map) {
    try {
      // Simple JSON conversion for logging
      final buffer = StringBuffer();
      buffer.write('{');
      map.forEach((key, value) {
        buffer.write('"$key": "${value.toString()}",');
      });
      buffer.write('}');
      return buffer.toString().replaceAll(',}', '}');
    } catch (e) {
      return '{"error": "Failed to serialize log data"}';
    }
  }

  /// Get service health status for monitoring
  static Map<String, dynamic> getServiceHealth() {
    final now = DateTime.now();
    return {
      'service_name': _serviceName,
      'status': _isCircuitOpen ? 'degraded' : 'healthy',
      'circuit_breaker_open': _isCircuitOpen,
      'failure_count': _failureCount,
      'max_failures': _maxFailures,
      'last_failure': _lastFailureTime?.toIso8601String(),
      'circuit_breaker_timeout': _circuitBreakerTimeout.inMinutes,
      'is_processing_upgrade': _isProcessingUpgrade,
      'last_upgrade_attempt': _lastUpgradeAttempt?.toIso8601String(),
      'debounce_delay_ms': _debounceDelay.inMilliseconds,
      'auth_check_timeout_ms': _authCheckTimeout.inMilliseconds,
      'timestamp': now.toIso8601String(),
    };
  }

  /// Check if service is healthy
  static bool get isServiceHealthy => !_isCircuitOpen && _failureCount < _maxFailures;

  /// Get service information for debugging
  static String get serviceInfo => '$_serviceName - Centralized premium upgrade service with auth validation, debouncing, navigation guards, circuit breaker, and comprehensive monitoring (Phase 5 implementation)';
}

/// Result of authentication check with detailed information
class AuthCheckResult {
  final bool isAuthenticated;
  final String? userId;
  final String? error;
  final bool sessionValid;

  const AuthCheckResult({
    required this.isAuthenticated,
    this.userId,
    this.error,
    required this.sessionValid,
  });

  @override
  String toString() {
    return 'AuthCheckResult(isAuthenticated: $isAuthenticated, userId: $userId, error: $error, sessionValid: $sessionValid)';
  }
}

/// Custom timeout exception for auth checks
class TimeoutException implements Exception {
  final String message;
  final Duration timeout;
  
  TimeoutException(this.message, this.timeout);
  
  @override
  String toString() => 'TimeoutException: $message (timeout: ${timeout.inSeconds}s)';
}
