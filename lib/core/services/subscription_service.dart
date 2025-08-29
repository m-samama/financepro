import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();
  static SubscriptionService get instance => _instance;
  SubscriptionService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Stream subscription for real-time updates
  StreamSubscription<DocumentSnapshot>? _userSubscription;
  
  // Current subscription data cache
  final ValueNotifier<SubscriptionData?> _subscriptionData = ValueNotifier(null);
  ValueListenable<SubscriptionData?> get subscriptionData => _subscriptionData;

  // Initialize the service and start listening to user changes
  void initialize() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  void _onAuthStateChanged(User? user) {
    _userSubscription?.cancel();
    
    if (user != null) {
      _startListeningToSubscription(user.uid);
    } else {
      _subscriptionData.value = null;
    }
  }

  void _startListeningToSubscription(String uid) {
    _userSubscription = _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
          _onUserDocumentChanged,
          onError: (error) {
            debugPrint('SubscriptionService: Error listening to user document: $error');
          },
        );
  }

  void _onUserDocumentChanged(DocumentSnapshot snapshot) {
    if (!snapshot.exists) {
      _subscriptionData.value = null;
      return;
    }

    final data = snapshot.data() as Map<String, dynamic>?;
    if (data == null) {
      _subscriptionData.value = null;
      return;
    }

    _subscriptionData.value = SubscriptionData.fromFirestore(data);
  }

  // Get current subscription data synchronously
  SubscriptionData? getCurrentSubscription() {
    return _subscriptionData.value;
  }

  // Get subscription data asynchronously (useful for one-time checks)
  Future<SubscriptionData?> getSubscriptionData() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (!doc.exists) return null;

      final data = doc.data();
      if (data == null) return null;

      return SubscriptionData.fromFirestore(data);
    } catch (e) {
      debugPrint('SubscriptionService: Error getting subscription data: $e');
      return null;
    }
  }

  // Check if user has premium access
  bool isPremium() {
    final subscription = _subscriptionData.value;
    if (subscription == null) return false;

    // Check lifetime premium
    if (subscription.isLifetime) return true;

    // Check active subscription
    if (subscription.isActive && subscription.expiresAt != null) {
      return subscription.expiresAt!.isAfter(DateTime.now());
    }

    return false;
  }

  // Check if subscription is cancelled but still active
  bool isCancelledButActive() {
    final subscription = _subscriptionData.value;
    if (subscription?.status != SubscriptionStatus.cancelled) return false;
    
    return subscription!.expiresAt?.isAfter(DateTime.now()) == true;
  }

  // Dispose resources
  void dispose() {
    _userSubscription?.cancel();
    _subscriptionData.dispose();
  }
}

enum SubscriptionStatus {
  active,
  cancelled,
  expired,
  paymentFailed,
  onHold,
  gracePeriod,
  paused,
  revoked,
  deferred,
}

enum SubscriptionType {
  monthly,
  lifetime,
}

class SubscriptionData {
  final SubscriptionType? type;
  final SubscriptionStatus? status;
  final bool isActive;
  final bool isLifetime;
  final DateTime? expiresAt;
  final DateTime? cancelledAt;
  final DateTime? lastUpdated;
  final bool autoRenewing;
  final String? platform;
  final String? productId;

  SubscriptionData({
    this.type,
    this.status,
    this.isActive = false,
    this.isLifetime = false,
    this.expiresAt,
    this.cancelledAt,
    this.lastUpdated,
    this.autoRenewing = false,
    this.platform,
    this.productId,
  });

  factory SubscriptionData.fromFirestore(Map<String, dynamic> data) {
    final entitlements = data['entitlements'] as Map<String, dynamic>?;
    
    // Check for lifetime premium
    final hasLifetimePremium = entitlements?['premium'] == true;
    if (hasLifetimePremium) {
      return SubscriptionData(
        type: SubscriptionType.lifetime,
        status: SubscriptionStatus.active,
        isActive: true,
        isLifetime: true,
        platform: entitlements?['premiumMeta']?['platform'],
        productId: entitlements?['premiumMeta']?['productId'],
      );
    }

    // Check for subscription data
    final subscription = entitlements?['subscription'] as Map<String, dynamic>?;
    if (subscription == null) {
      return SubscriptionData(); // No subscription
    }

    // Parse subscription status
    final statusString = subscription['status'] as String?;
    SubscriptionStatus? status;
    if (statusString != null) {
      switch (statusString) {
        case 'active':
          status = SubscriptionStatus.active;
          break;
        case 'cancelled':
          status = SubscriptionStatus.cancelled;
          break;
        case 'expired':
          status = SubscriptionStatus.expired;
          break;
        case 'payment_failed':
          status = SubscriptionStatus.paymentFailed;
          break;
        case 'on_hold':
          status = SubscriptionStatus.onHold;
          break;
        case 'grace_period':
          status = SubscriptionStatus.gracePeriod;
          break;
        case 'paused':
          status = SubscriptionStatus.paused;
          break;
        case 'revoked':
          status = SubscriptionStatus.revoked;
          break;
        case 'deferred':
          status = SubscriptionStatus.deferred;
          break;
      }
    }

    // Parse dates
    DateTime? expiresAt;
    final expiresAtTimestamp = subscription['expiresAt'] as Timestamp?;
    if (expiresAtTimestamp != null) {
      expiresAt = expiresAtTimestamp.toDate();
    }

    DateTime? cancelledAt;
    final cancelledAtTimestamp = subscription['cancelledAt'] as Timestamp?;
    if (cancelledAtTimestamp != null) {
      cancelledAt = cancelledAtTimestamp.toDate();
    }

    DateTime? lastUpdated;
    final lastUpdatedTimestamp = subscription['lastUpdated'] as Timestamp?;
    if (lastUpdatedTimestamp != null) {
      lastUpdated = lastUpdatedTimestamp.toDate();
    }

    return SubscriptionData(
      type: SubscriptionType.monthly,
      status: status,
      isActive: subscription['active'] == true,
      isLifetime: false,
      expiresAt: expiresAt,
      cancelledAt: cancelledAt,
      lastUpdated: lastUpdated,
      autoRenewing: subscription['autoRenewing'] == true,
      platform: subscription['platform'],
      productId: subscription['productId'],
    );
  }

  // Helper methods for UI display
  String getDisplayTitle() {
    if (isLifetime) return 'Lifetime Premium';
    
    switch (status) {
      case SubscriptionStatus.active:
        return 'Monthly Premium';
      case SubscriptionStatus.cancelled:
        return 'Premium (Cancelled)';
      case SubscriptionStatus.expired:
        return 'Premium (Expired)';
      case SubscriptionStatus.paymentFailed:
        return 'Premium (Payment Issue)';
      case SubscriptionStatus.onHold:
        return 'Premium (On Hold)';
      case SubscriptionStatus.gracePeriod:
        return 'Premium (Grace Period)';
      case SubscriptionStatus.paused:
        return 'Premium (Paused)';
      case SubscriptionStatus.revoked:
        return 'Premium (Revoked)';
      case SubscriptionStatus.deferred:
        return 'Premium (Deferred)';
      default:
        return 'Standard Plan';
    }
  }

  String getDisplaySubtitle() {
    if (isLifetime) return 'All features unlocked forever';
    
    if (expiresAt != null) {
      final dateStr = _formatDate(expiresAt!);
      switch (status) {
        case SubscriptionStatus.active:
          return 'Next billing: $dateStr';
        case SubscriptionStatus.cancelled:
          return 'Access until: $dateStr';
        case SubscriptionStatus.gracePeriod:
          return 'Grace period until: $dateStr';
        default:
          return 'Expires: $dateStr';
      }
    }
    
    switch (status) {
      case SubscriptionStatus.expired:
        return 'Subscription has expired';
      case SubscriptionStatus.paymentFailed:
        return 'Payment failed - please update payment method';
      case SubscriptionStatus.onHold:
        return 'Subscription is on hold';
      case SubscriptionStatus.paused:
        return 'Subscription is paused';
      case SubscriptionStatus.revoked:
        return 'Subscription has been revoked';
      case SubscriptionStatus.deferred:
        return 'Subscription is deferred';
      default:
        return 'Limited features';
    }
  }

  bool canUpgradeToLifetime() {
    return type == SubscriptionType.monthly && 
           (status == SubscriptionStatus.active || status == SubscriptionStatus.cancelled);
  }

  bool canResubscribe() {
    return status == SubscriptionStatus.cancelled || 
           status == SubscriptionStatus.expired ||
           status == SubscriptionStatus.revoked;
  }

  bool showManageOptions() {
    return type == SubscriptionType.monthly;
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}/${date.year}';
  }
}
