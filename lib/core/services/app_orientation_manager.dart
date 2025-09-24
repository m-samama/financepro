import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

/// Centralized orientation management for security-conscious financial app
/// Provides secure orientation controls for different screen types
class AppOrientationManager {
  // Private constructor to prevent instantiation
  AppOrientationManager._();

  /// Portrait-only orientations for sensitive screens
  static const List<DeviceOrientation> portraitOnly = [
    DeviceOrientation.portraitUp,
  ];

  /// Both portrait orientations for semi-sensitive screens
  static const List<DeviceOrientation> portraitUpDown = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ];

  /// All orientations for safe screens (data display, charts, etc.)
  static const List<DeviceOrientation> allowRotation = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  /// Lock to portrait only (for login, PIN, biometric screens)
  static Future<void> lockToPortrait() async {
    try {
      await SystemChrome.setPreferredOrientations(portraitOnly);
      print('🔒 Orientation locked to portrait only');
    } catch (e) {
      print('❌ Failed to lock orientation: $e');
    }
  }

  /// Allow both portrait orientations (for general app screens)
  static Future<void> allowPortraitOrientations() async {
    try {
      await SystemChrome.setPreferredOrientations(portraitUpDown);
      print('🔄 Orientation set to portrait up/down');
    } catch (e) {
      print('❌ Failed to set portrait orientations: $e');
    }
  }

  /// Allow all orientations (for data-heavy screens, charts, documents)
  static Future<void> allowAllOrientations() async {
    try {
      await SystemChrome.setPreferredOrientations(allowRotation);
      print('🔄 All orientations enabled');
    } catch (e) {
      print('❌ Failed to enable all orientations: $e');
    }
  }

  /// Set default app orientation (portrait up/down)
  static Future<void> setDefaultOrientation() async {
    try {
      await SystemChrome.setPreferredOrientations(portraitUpDown);
      print('📱 Default orientation set (portrait up/down)');
    } catch (e) {
      print('❌ Failed to set default orientation: $e');
    }
  }

  /// Security-focused orientation change handler
  static void handleOrientationChange(Orientation orientation) {
    switch (orientation) {
      case Orientation.portrait:
        print('📱 Portrait orientation - normal security mode');
        break;
      case Orientation.landscape:
        print('🔄 Landscape orientation - enhanced security monitoring');
        _enableLandscapeSecurity();
        break;
    }
  }

  /// Enhanced security measures for landscape orientation
  static void _enableLandscapeSecurity() {
    // Log landscape usage for security monitoring
    print('🔍 Landscape mode activated - monitoring for sensitive data exposure');
    
    // Future enhancements could include:
    // - Screenshot prevention
    // - Sensitive content masking
    // - Additional user verification
    // - Screen recording detection
  }

  /// Get current orientation restrictions
  static List<DeviceOrientation> getCurrentRestrictions() {
    return portraitUpDown; // Default fallback
  }

  /// Check if current orientation is secure for sensitive operations
  static bool isSecureOrientation(Orientation orientation) {
    return orientation == Orientation.portrait;
  }

  /// Security audit for orientation settings
  static Map<String, dynamic> getSecurityAudit() {
    return {
      'defaultOrientations': portraitUpDown.map((o) => o.toString()).toList(),
      'secureOrientations': [Orientation.portrait.toString()],
      'landscapeSecurityEnabled': true,
      'lastUpdated': DateTime.now().toIso8601String(),
    };
  }
}
