import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralized entitlement state (e.g., Premium) with offline cache and live Firestore sync.
class EntitlementsService {
  EntitlementsService._internal();
  static final EntitlementsService instance = EntitlementsService._internal();

  final ValueNotifier<bool> isPremium = ValueNotifier<bool>(false);

  static const String _prefsKeyPremium = 'entitlement_premium';

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSubscription;
  bool _debugOverride = false;

  Future<void> initialize() async {
    // Load cached value first for fast UI gating
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getBool(_prefsKeyPremium) ?? false;
      isPremium.value = cached;
    } catch (_) {}

    // Listen to auth changes and wire Firestore subscription
    FirebaseAuth.instance.authStateChanges().listen((user) {
      _attachUserListener(user?.uid);
    });

    // Attach immediately for current user
    _attachUserListener(FirebaseAuth.instance.currentUser?.uid);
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
      final entitlements = (data['entitlements'] as Map<String, dynamic>?) ?? {};
      final premium = (entitlements['premium'] as bool?) ?? false;
      _setPremium(premium);
    }, onError: (_) {
      // Keep last known value on errors
    });
  }

  Future<void> _setPremium(bool value) async {
    if (_debugOverride) {
      return;
    }
    if (isPremium.value == value) return;
    isPremium.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKeyPremium, value);
    } catch (_) {}
  }

  /// Dev-only: override premium locally without server writes.
  void setDebugPremium(bool enabled) {
    _debugOverride = enabled;
    isPremium.value = enabled;
  }

  /// Clear local override (resume server-driven state).
  Future<void> clearDebugOverride() async {
    _debugOverride = false;
    // Re-emit cached/server value by reattaching listener
    _attachUserListener(FirebaseAuth.instance.currentUser?.uid);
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
}


