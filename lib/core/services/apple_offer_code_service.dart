import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

/// Service for handling Apple Offer Code redemption
/// Provides native iOS redemption sheet with fallback support
class AppleOfferCodeService {
  AppleOfferCodeService._internal();
  static final AppleOfferCodeService instance = AppleOfferCodeService._internal();

  static const _channel = MethodChannel('com.financetracker.prosperpro/iap');
  static const _featureFlagKey = 'use_native_redemption_sheet';
  
  /// Check if native redemption sheet should be used
  /// Returns true if feature flag is enabled AND platform is iOS 14+
  Future<bool> shouldUseNativeSheet() async {
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      final useNative = remoteConfig.getBool(_featureFlagKey);
      
      // Only use native on iOS
      if (!Platform.isIOS) return false;
      
      return useNative;
    } catch (e) {
      debugPrint('⚠️ [AppleOfferCodeService] Error reading feature flag: $e');
      // Default to false (use legacy) if feature flag fails
      return false;
    }
  }

  /// Present Apple's native code redemption sheet (iOS 14+ only)
  /// Returns true if successfully presented, false if unavailable
  /// Throws PlatformException on errors
  Future<bool> presentNativeRedemptionSheet(BuildContext context) async {
    if (!Platform.isIOS) {
      debugPrint('⚠️ [AppleOfferCodeService] Native sheet only available on iOS');
      _showPlatformUnsupportedDialog(context);
      return false;
    }

    try {
      debugPrint('📱 [AppleOfferCodeService] Invoking native redemption sheet...');
      
      await _channel
          .invokeMethod('presentCodeRedemptionSheet')
          .timeout(
            const Duration(seconds: 4),
            onTimeout: () {
              throw TimeoutException('Redemption sheet timed out');
            },
          );
      
      debugPrint('✅ [AppleOfferCodeService] Native sheet presented successfully');
      return true;
      
    } on PlatformException catch (e) {
      debugPrint('❌ [AppleOfferCodeService] Platform error: ${e.code} - ${e.message}');
      
      if (e.code == 'UNAVAILABLE') {
        _showUnavailableDialog(context, 'This feature requires iOS 14 or later.');
      } else {
        _showUnavailableDialog(context, e.message ?? 'Could not open redemption sheet.');
      }
      
      return false;
      
    } on TimeoutException catch (e) {
      debugPrint('⏱️ [AppleOfferCodeService] Timeout: $e');
      _showUnavailableDialog(context, 'Request timed out. Please try again.');
      return false;
      
    } catch (e) {
      debugPrint('❌ [AppleOfferCodeService] Unexpected error: $e');
      _showUnavailableDialog(context, 'An unexpected error occurred.');
      return false;
    }
  }

  /// Show dialog for platform not supported (Android, Web, etc.)
  void _showPlatformUnsupportedDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: Colors.blue),
            SizedBox(width: 8),
            Text('Offer Codes'),
          ],
        ),
        content: const Text(
          'Offer code redemption is currently available only on iOS.\n\n'
          'If you received an offer code via email or link, you can redeem it by:\n'
          '1. Opening the link on your iOS device\n'
          '2. Following the redemption steps in the App Store',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Show dialog when native sheet is unavailable or errors
  void _showUnavailableDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.orange),
            SizedBox(width: 8),
            Text('Redemption Unavailable'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 16),
            const Text(
              'Alternative ways to redeem:\n'
              '• Use the redemption link sent to your email\n'
              '• Open App Store → Account → Redeem Gift Card or Code\n'
              '• Contact support for assistance',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Show redemption instructions with URL option
  void showRedemptionInstructions(BuildContext context, {String? redemptionUrl}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.card_giftcard, color: Colors.green),
            SizedBox(width: 8),
            Text('Redeem Offer Code'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'To redeem your offer code:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              const Text('1. Open the App Store app'),
              const SizedBox(height: 8),
              const Text('2. Tap your profile icon (top right)'),
              const SizedBox(height: 8),
              const Text('3. Tap "Redeem Gift Card or Code"'),
              const SizedBox(height: 8),
              const Text('4. Enter your offer code'),
              if (redemptionUrl != null) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  'Or tap the button below to open the redemption link:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    // TODO: Open URL in browser
                    // You can use url_launcher package here
                    debugPrint('Open redemption URL: $redemptionUrl');
                    Navigator.of(ctx).pop();
                  },
                  icon: const Icon(Icons.open_in_browser, size: 18),
                  label: const Text('Open Redemption Link'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);
  
  @override
  String toString() => message;
}

