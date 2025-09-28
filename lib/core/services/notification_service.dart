import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for handling FCM notifications for reward assignments
/// Manages notification permissions, token management, and notification handling
class NotificationService {
  static const String _serviceName = 'NotificationService';
  
  // SharedPreferences keys
  static const String _fcmTokenKey = 'fcm_token';
  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _lastNotificationCheckKey = 'last_notification_check';
  
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();
  
  static NotificationService get instance => _instance;
  
  FirebaseMessaging? _messaging;
  StreamController<Map<String, dynamic>>? _notificationController;
  String? _currentToken;
  bool _notificationsEnabled = true;
  
  /// Initialize the notification service
  Future<void> initialize() async {
    try {
      print('$_serviceName: 🔧 Initializing notification service...');
      
      // Initialize Firebase Messaging
      _messaging = FirebaseMessaging.instance;
      
      // Initialize notification controller
      _notificationController = StreamController<Map<String, dynamic>>.broadcast();
      
      // Load settings
      await _loadSettings();
      
      // Request permission
      await _requestPermission();
      
      // Get FCM token
      await _getFCMToken();
      
      // Set up message handlers
      _setupMessageHandlers();
      
      print('$_serviceName: ✅ Notification service initialized');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to initialize: $e');
      rethrow;
    }
  }
  
  /// Load notification settings from SharedPreferences
  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _notificationsEnabled = prefs.getBool(_notificationsEnabledKey) ?? true;
      
      print('$_serviceName: 📱 Notifications enabled: $_notificationsEnabled');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to load settings: $e');
    }
  }
  
  /// Request notification permission
  Future<bool> _requestPermission() async {
    try {
      final settings = await _messaging!.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      
      final authorized = settings.authorizationStatus == AuthorizationStatus.authorized ||
                        settings.authorizationStatus == AuthorizationStatus.provisional;
      
      print('$_serviceName: 🔔 Notification permission: ${settings.authorizationStatus}');
      
      return authorized;
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to request permission: $e');
      return false;
    }
  }
  
  /// Get FCM token
  Future<String?> _getFCMToken() async {
    try {
      _currentToken = await _messaging!.getToken();
      
      if (_currentToken != null) {
        print('$_serviceName: 🔑 FCM token obtained: ${_currentToken!.substring(0, 20)}...');
        
        // Save token locally
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_fcmTokenKey, _currentToken!);
        
        // Update token in Firestore
        await _updateTokenInFirestore();
        
      } else {
        print('$_serviceName: ⚠️ Failed to get FCM token');
      }
      
      return _currentToken;
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to get FCM token: $e');
      return null;
    }
  }
  
  /// Update FCM token in Firestore
  Future<void> _updateTokenInFirestore() async {
    try {
      if (_currentToken == null) return;
      
      final user = FirebaseFirestore.instance.collection('users').doc(_currentToken);
      await user.set({
        'fcmToken': _currentToken,
        'lastUpdated': FieldValue.serverTimestamp(),
        'platform': 'flutter',
      }, SetOptions(merge: true));
      
      print('$_serviceName: ✅ FCM token updated in Firestore');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to update FCM token in Firestore: $e');
    }
  }
  
  /// Set up message handlers
  void _setupMessageHandlers() {
    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('$_serviceName: 📨 Foreground message received: ${message.messageId}');
      _handleNotification(message);
    });
    
    // Handle background messages
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    
    // Handle message opened app
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('$_serviceName: 📱 Message opened app: ${message.messageId}');
      _handleNotification(message);
    });
    
    // Handle initial message (app opened from terminated state)
    _messaging!.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('$_serviceName: 🚀 App opened from message: ${message.messageId}');
        _handleNotification(message);
      }
    });
  }
  
  /// Handle notification
  void _handleNotification(RemoteMessage message) {
    try {
      final data = message.data;
      final notification = message.notification;
      
      print('$_serviceName: 📋 Notification data: $data');
      print('$_serviceName: 📋 Notification title: ${notification?.title}');
      print('$_serviceName: 📋 Notification body: ${notification?.body}');
      
      // Parse notification type
      final type = data['type'] ?? 'unknown';
      final rewardId = data['rewardId'];
      final achievementId = data['achievementId'];
      final activityId = data['activityId'];
      
      // Create notification object
      final notificationData = {
        'id': message.messageId,
        'type': type,
        'title': notification?.title ?? 'New Reward!',
        'body': notification?.body ?? 'You have a new reward waiting for you!',
        'data': data,
        'timestamp': DateTime.now().toIso8601String(),
        'rewardId': rewardId,
        'achievementId': achievementId,
        'activityId': activityId,
      };
      
      // Notify listeners
      _notificationController?.add(notificationData);
      
      // Handle specific notification types
      switch (type) {
        case 'reward_assigned':
          _handleRewardAssigned(notificationData);
          break;
        case 'achievement_earned':
          _handleAchievementEarned(notificationData);
          break;
        case 'activity_available':
          _handleActivityAvailable(notificationData);
          break;
        default:
          print('$_serviceName: ❓ Unknown notification type: $type');
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to handle notification: $e');
    }
  }
  
  /// Handle reward assigned notification
  void _handleRewardAssigned(Map<String, dynamic> notification) {
    print('$_serviceName: 🎁 Reward assigned: ${notification['rewardId']}');
    // Additional reward-specific handling can be added here
  }
  
  /// Handle achievement earned notification
  void _handleAchievementEarned(Map<String, dynamic> notification) {
    print('$_serviceName: 🏆 Achievement earned: ${notification['achievementId']}');
    // Additional achievement-specific handling can be added here
  }
  
  /// Handle activity available notification
  void _handleActivityAvailable(Map<String, dynamic> notification) {
    print('$_serviceName: 🎯 Activity available: ${notification['activityId']}');
    // Additional activity-specific handling can be added here
  }
  
  /// Send notification to user
  Future<bool> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? rewardId,
    String? achievementId,
    String? activityId,
    Map<String, dynamic>? data,
  }) async {
    try {
      print('$_serviceName: 📤 Sending notification to user: $userId');
      
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('sendNotificationToUser');
      
      final result = await callable.call({
        'userId': userId,
        'title': title,
        'body': body,
        'type': type,
        'rewardId': rewardId,
        'achievementId': achievementId,
        'activityId': activityId,
        'data': data ?? {},
      });
      
      if (result.data['success'] == true) {
        print('$_serviceName: ✅ Notification sent successfully');
        return true;
      } else {
        print('$_serviceName: ❌ Failed to send notification: ${result.data['message']}');
        return false;
      }
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to send notification: $e');
      return false;
    }
  }
  
  /// Enable/disable notifications
  Future<void> setNotificationsEnabled(bool enabled) async {
    try {
      _notificationsEnabled = enabled;
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_notificationsEnabledKey, enabled);
      
      print('$_serviceName: 🔔 Notifications ${enabled ? 'enabled' : 'disabled'}');
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to set notification preference: $e');
    }
  }
  
  /// Check if notifications are enabled
  bool get notificationsEnabled => _notificationsEnabled;
  
  /// Get current FCM token
  String? get currentToken => _currentToken;
  
  /// Stream of notifications
  Stream<Map<String, dynamic>> get notificationStream {
    return _notificationController?.stream ?? Stream.empty();
  }
  
  /// Refresh FCM token
  Future<String?> refreshToken() async {
    try {
      print('$_serviceName: 🔄 Refreshing FCM token...');
      
      await _messaging!.deleteToken();
      _currentToken = await _messaging!.getToken();
      
      if (_currentToken != null) {
        await _updateTokenInFirestore();
        print('$_serviceName: ✅ FCM token refreshed');
      }
      
      return _currentToken;
      
    } catch (e) {
      print('$_serviceName: ❌ Failed to refresh FCM token: $e');
      return null;
    }
  }
  
  /// Dispose resources
  void dispose() {
    _notificationController?.close();
    _notificationController = null;
  }
}

/// Background message handler
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('NotificationService: 📨 Background message received: ${message.messageId}');
  
  // Handle background message processing here
  // This function runs in a separate isolate
}

