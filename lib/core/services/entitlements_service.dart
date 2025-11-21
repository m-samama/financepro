import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'rewards_state_manager.dart';
import 'user_rewards_service.dart';

/// Centralized entitlement state (e.g., Premium) with offline cache and live Firestore sync.
class EntitlementsService {
  EntitlementsService._internal();
  static final EntitlementsService instance = EntitlementsService._internal();

  final ValueNotifier<bool> isPremium = ValueNotifier<bool>(false);

  static const String _prefsKeyPremium = 'entitlement_premium';

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSubscription;
  bool _debugOverride = false;
  bool _optimisticPremium = false; // Optimistic flag for immediate access
  Timer? _optimisticTimer; // Timer to clear optimistic flag
  bool _wasPremiumBefore = false; // Track previous premium status

  Future<void> initialize() async {
    print('🔧 EntitlementsService.initialize() called');
    
    // Load cached value first for fast UI gating
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getBool(_prefsKeyPremium) ?? false;
      isPremium.value = cached;
      print('🔧 Loaded cached premium status: $cached');
    } catch (e) {
      print('❌ Error loading cached premium status: $e');
    }

    // Listen to auth changes and wire Firestore subscription
    FirebaseAuth.instance.authStateChanges().listen((user) {
      print('🔧 Auth state changed: ${user?.uid ?? 'null'}');
      _attachUserListener(user?.uid);
    });

    // Attach immediately for current user
    final currentUser = FirebaseAuth.instance.currentUser;
    print('🔧 Current user: ${currentUser?.uid ?? 'null'}');
    _attachUserListener(currentUser?.uid);
  }

  void _attachUserListener(String? uid) {
    _userDocSubscription?.cancel();
    if (uid == null) {
      _setPremium(false);
      return;
    }
    _userDocSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((doc) {
      final data = doc.data() ?? {};
      
      // Check both the new entitlements structure and the legacy accountStatus
      final entitlements = (data['entitlements'] as Map<String, dynamic>?) ?? {};
      final premiumFromEntitlements = (entitlements['premium'] as bool?) ?? false;
      
      // Check subscription-based premium
      final subscription = entitlements['subscription'] as Map<String, dynamic>?;
      final subscriptionActive = subscription?['active'] as bool? ?? false;
      final expiresAt = subscription?['expiresAt'] as Timestamp?;
      final premiumFromSubscription = subscriptionActive && expiresAt != null && 
          expiresAt.toDate().isAfter(DateTime.now());
      
      // Check premiumUntil (fallback for subscriptions)
      final premiumUntil = entitlements['premiumUntil'] as Timestamp?;
      final premiumFromUntil = premiumUntil != null && 
          premiumUntil.toDate().isAfter(DateTime.now());
      
      // Also check accountStatus for "Premium Member"
      final accountStatus = (data['accountStatus'] as String?) ?? '';
      final premiumFromStatus = accountStatus == 'Premium Member';
      
      // User is premium if any condition is true
      final premium = premiumFromEntitlements || premiumFromSubscription || premiumFromUntil || premiumFromStatus;
      
      print('🔍 Premium status check: entitlements.premium=$premiumFromEntitlements, accountStatus="$accountStatus" -> isPremium=$premium');
      print('🔍 Subscription check: active=$subscriptionActive, expiresAt=$expiresAt, premiumFromSubscription=$premiumFromSubscription');
      print('🔍 PremiumUntil check: $premiumUntil, premiumFromUntil=$premiumFromUntil');
      
      _setPremium(premium);
      
      // Ensure RewardsStateManager is initialized to handle premium changes
      _ensureRewardsStateManagerInitialized();
      
      // Also directly ensure achievements are created when user becomes premium
      if (premium && !_wasPremiumBefore) {
        _ensureAchievementsForNewPremiumUser();
      }
      _wasPremiumBefore = premium;
    }, onError: (error) {
      print('❌ Error in entitlements listener: $error');
      // Keep last known value on errors
    });
  }

  /// Ensure RewardsStateManager is initialized to handle premium status changes
  void _ensureRewardsStateManagerInitialized() {
    try {
      final rewardsStateManager = RewardsStateManager.instance;
      // Initialize if not already done
      rewardsStateManager.initialize().catchError((e) {
        print('❌ Error initializing RewardsStateManager: $e');
      });
    } catch (e) {
      print('❌ Error ensuring RewardsStateManager initialization: $e');
    }
  }

  /// Directly ensure achievements are created for new premium users
  void _ensureAchievementsForNewPremiumUser() {
    print('🎁 User just became premium! Directly ensuring achievements...');
    try {
      // Try both methods to ensure achievements are created
      UserRewardsService.ensureInitialAchievements().catchError((error) {
        print('❌ Error ensuring initial achievements: $error');
      });
      
      // Also try the direct welcome gift method
      UserRewardsService.ensureWelcomeGiftForPremiumUser().then((success) {
        if (success) {
          print('✅ Welcome gift created successfully');
        } else {
          print('❌ Failed to create welcome gift');
        }
      }).catchError((error) {
        print('❌ Error creating welcome gift: $error');
      });
    } catch (e) {
      print('❌ Error ensuring achievements for new premium user: $e');
    }
  }

  /// Enable optimistic premium access immediately after purchase
  /// This gives the user instant access while waiting for Firestore to sync
  void enableOptimisticPremium() {
    print('🚀 Enabling optimistic premium access');
    _optimisticPremium = true;
    isPremium.value = true;
    
    // Cancel existing timer if any
    _optimisticTimer?.cancel();
    
    // Set a safety timer to clear the flag after 60 seconds
    // This prevents getting stuck in optimistic mode if backend fails
    _optimisticTimer = Timer(const Duration(seconds: 60), () {
      print('⏰ Optimistic premium timer expired, reverting to server truth');
      _optimisticPremium = false;
      // Re-evaluate based on last known server state (or re-fetch)
      _attachUserListener(FirebaseAuth.instance.currentUser?.uid);
    });
  }

  Future<void> _setPremium(bool value) async {
    print('🔧 _setPremium called with value: $value');
    print('🔧 Current debug override: $_debugOverride');
    print('🔧 Current isPremium value: ${isPremium.value}');
    
    if (_debugOverride) {
      print('🔧 Debug override is active, ignoring server value');
      return;
    }
    
    // If we are in optimistic mode and the server says "false", ignore it
    // This prevents the UI from flickering back to free mode while waiting for sync
    if (_optimisticPremium && !value) {
      print('🚀 Optimistic premium active, ignoring server "false" value');
      return;
    }
    
    // If server confirms premium (value == true), we can clear the optimistic flag
    if (_optimisticPremium && value) {
      print('✅ Server confirmed premium, clearing optimistic flag');
      _optimisticPremium = false;
      _optimisticTimer?.cancel();
    }

    if (isPremium.value == value) {
      print('🔧 Premium value unchanged, no update needed');
      return;
    }
    
    print('🔧 Updating premium status from ${isPremium.value} to $value');
    isPremium.value = value;
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKeyPremium, value);
      print('🔧 Premium status cached: $value');
    } catch (e) {
      print('❌ Error caching premium status: $e');
    }
  }

  /// Dev-only: override premium locally without server writes.
  /// TEMPORARILY DISABLED to test real purchase flow
  // void setDebugPremium(bool enabled) {
  //   _debugOverride = enabled;
  //   isPremium.value = enabled;
  // }

  /// Clear local override (resume server-driven state).
  /// Note: Debug override is currently disabled
  Future<void> clearDebugOverride() async {
    print('🔧 clearDebugOverride called (debug override is disabled)');
    _debugOverride = false;
    // Re-emit cached/server value by reattaching listener
    _attachUserListener(FirebaseAuth.instance.currentUser?.uid);
  }

  /// Force refresh entitlements from Firestore
  Future<void> refreshEntitlements() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      print('🔧 No user signed in, cannot refresh entitlements');
      return;
    }
    
    print('🔧 Forcing entitlements refresh for user: ${currentUser.uid}');
    
    try {
      // Fetch the latest user document
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();
      
      if (doc.exists) {
        final data = doc.data() ?? {};
        final entitlements = (data['entitlements'] as Map<String, dynamic>?) ?? {};
        final premiumFromEntitlements = (entitlements['premium'] as bool?) ?? false;
        
        // Check subscription-based premium
        final subscription = entitlements['subscription'] as Map<String, dynamic>?;
        final subscriptionActive = subscription?['active'] as bool? ?? false;
        final expiresAt = subscription?['expiresAt'] as Timestamp?;
        final premiumFromSubscription = subscriptionActive && expiresAt != null && 
            expiresAt.toDate().isAfter(DateTime.now());
        
        // Check premiumUntil (fallback for subscriptions)
        final premiumUntil = entitlements['premiumUntil'] as Timestamp?;
        final premiumFromUntil = premiumUntil != null && 
            premiumUntil.toDate().isAfter(DateTime.now());
        
        // Also check accountStatus for "Premium Member"
        final accountStatus = (data['accountStatus'] as String?) ?? '';
        final premiumFromStatus = accountStatus == 'Premium Member';
        
        // User is premium if any condition is true
        final premium = premiumFromEntitlements || premiumFromSubscription || premiumFromUntil || premiumFromStatus;
        
        print('🔧 Refresh result: entitlements.premium=$premiumFromEntitlements, accountStatus="$accountStatus" -> isPremium=$premium');
        print('🔧 Subscription refresh: active=$subscriptionActive, expiresAt=$expiresAt, premiumFromSubscription=$premiumFromSubscription');
        print('🔧 PremiumUntil refresh: $premiumUntil, premiumFromUntil=$premiumFromUntil');
        
        // Update the premium status
        await _setPremium(premium);
        
        // Also update the cache
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(_prefsKeyPremium, premium);
        } catch (e) {
          print('❌ Error updating premium cache: $e');
        }
      } else {
        print('🔧 User document not found during refresh');
        await _setPremium(false);
      }
    } catch (e) {
      print('❌ Error refreshing entitlements: $e');
    }
  }

  void dispose() {
    _userDocSubscription?.cancel();
  }

  /// Hard reset used on logout to ensure all premium UI is gated again.
  Future<void> resetOnLogout() async {
    _debugOverride = false;
    _userDocSubscription?.cancel();
    isPremium.value = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKeyPremium, false);
    } catch (_) {}
  }

  /// Debug method to check current premium status
  void debugPremiumStatus() {
    final currentUser = FirebaseAuth.instance.currentUser;
    print('🔍 === PREMIUM STATUS DEBUG ===');
    print('🔍 Current user: ${currentUser?.uid ?? 'null'}');
    print('🔍 Debug override: $_debugOverride');
    print('🔍 Current isPremium value: ${isPremium.value}');
    print('�� Cached premium: ${_getCachedPremium()}');
    
    if (currentUser != null) {
      FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get()
          .then((doc) {
        if (doc.exists) {
          final data = doc.data() ?? {};
          final entitlements = (data['entitlements'] as Map<String, dynamic>?) ?? {};
          final premiumFromEntitlements = (entitlements['premium'] as bool?) ?? false;
          final accountStatus = (data['accountStatus'] as String?) ?? '';
          
          print('🔍 Firestore data:');
          print('🔍 - entitlements.premium: $premiumFromEntitlements');
          print('🔍 - accountStatus: "$accountStatus"');
          print('🔍 - Should be premium: ${premiumFromEntitlements || accountStatus == 'Premium Member'}');
        } else {
          print('🔍 User document does not exist');
        }
      }).catchError((error) {
        print('❌ Error fetching user document: $error');
      });
    }
    print('🔍 === END PREMIUM STATUS DEBUG ===');
  }

  /// Get cached premium status
  bool _getCachedPremium() {
    try {
      // This is a synchronous way to get the cached value
      // Note: This won't work in practice, but it's useful for debugging
      return false; // Placeholder
    } catch (_) {
      return false;
    }
  }
}


