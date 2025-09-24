import 'package:flutter/material.dart';
import '../core/services/app_orientation_manager.dart';

/// Wrapper widget for screens that require enhanced security
/// Automatically locks orientation to portrait for sensitive operations
class SecureScreenWrapper extends StatefulWidget {
  final Widget child;
  final bool lockToPortraitOnly;
  final String? screenName;
  final VoidCallback? onOrientationChange;

  const SecureScreenWrapper({
    super.key,
    required this.child,
    this.lockToPortraitOnly = true,
    this.screenName,
    this.onOrientationChange,
  });

  @override
  State<SecureScreenWrapper> createState() => _SecureScreenWrapperState();
}

class _SecureScreenWrapperState extends State<SecureScreenWrapper>
    with WidgetsBindingObserver {
  Orientation? _currentOrientation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applySecuritySettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restoreDefaultOrientation();
    super.dispose();
  }

  /// Apply security settings based on screen requirements
  Future<void> _applySecuritySettings() async {
    if (widget.lockToPortraitOnly) {
      await AppOrientationManager.lockToPortrait();
      print('🔒 ${widget.screenName ?? 'Secure screen'} locked to portrait');
    } else {
      await AppOrientationManager.allowPortraitOrientations();
      print('🔄 ${widget.screenName ?? 'Screen'} set to portrait orientations');
    }
  }

  /// Restore default orientation when leaving secure screen
  Future<void> _restoreDefaultOrientation() async {
    await AppOrientationManager.setDefaultOrientation();
    print('📱 Default orientation restored after ${widget.screenName ?? 'secure screen'}');
  }

  /// Monitor orientation changes for security
  @override
  void didChangeMetrics() {
    final orientation = MediaQuery.of(context).orientation;
    if (_currentOrientation != orientation) {
      _currentOrientation = orientation;
      AppOrientationManager.handleOrientationChange(orientation);
      
      // Notify parent of orientation change
      widget.onOrientationChange?.call();
      
      // Log security event
      print('🔄 Orientation changed to ${orientation.name} on ${widget.screenName ?? 'secure screen'}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// Pre-configured secure screen wrapper for authentication screens
class AuthSecureScreen extends StatelessWidget {
  final Widget child;
  final String? screenName;

  const AuthSecureScreen({
    super.key,
    required this.child,
    this.screenName,
  });

  @override
  Widget build(BuildContext context) {
    return SecureScreenWrapper(
      lockToPortraitOnly: true,
      screenName: screenName ?? 'Authentication',
      child: child,
    );
  }
}

/// Pre-configured secure screen wrapper for PIN/biometric screens
class PinSecureScreen extends StatelessWidget {
  final Widget child;
  final String? screenName;

  const PinSecureScreen({
    super.key,
    required this.child,
    this.screenName,
  });

  @override
  Widget build(BuildContext context) {
    return SecureScreenWrapper(
      lockToPortraitOnly: true,
      screenName: screenName ?? 'PIN Entry',
      child: child,
    );
  }
}

/// Pre-configured secure screen wrapper for financial data entry
class FinancialSecureScreen extends StatelessWidget {
  final Widget child;
  final String? screenName;

  const FinancialSecureScreen({
    super.key,
    required this.child,
    this.screenName,
  });

  @override
  Widget build(BuildContext context) {
    return SecureScreenWrapper(
      lockToPortraitOnly: true,
      screenName: screenName ?? 'Financial Data',
      child: child,
    );
  }
}

/// Pre-configured wrapper for data display screens (allows rotation)
class DataDisplayScreen extends StatelessWidget {
  final Widget child;
  final String? screenName;
  final bool allowAllOrientations;

  const DataDisplayScreen({
    super.key,
    required this.child,
    this.screenName,
    this.allowAllOrientations = false,
  });

  @override
  Widget build(BuildContext context) {
    return SecureScreenWrapper(
      lockToPortraitOnly: false,
      screenName: screenName ?? 'Data Display',
      onOrientationChange: () {
        if (allowAllOrientations) {
          AppOrientationManager.allowAllOrientations();
        }
      },
      child: child,
    );
  }
}

/// Abstract class for screens that need orientation security
abstract class OrientationSecurityMixin<T extends StatefulWidget> extends State<T> with WidgetsBindingObserver {
  bool _isSecureMode = false;
  String? _screenName;

  /// Initialize security for the screen
  void initOrientationSecurity({
    bool lockToPortrait = true,
    String? screenName,
  }) {
    _isSecureMode = lockToPortrait;
    _screenName = screenName ?? runtimeType.toString();
    
    WidgetsBinding.instance.addObserver(this);
    
    if (_isSecureMode) {
      AppOrientationManager.lockToPortrait();
    } else {
      AppOrientationManager.allowPortraitOrientations();
    }
  }

  /// Clean up orientation settings
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppOrientationManager.setDefaultOrientation();
    super.dispose();
  }

  /// Handle orientation changes
  @override
  void didChangeMetrics() {
    final orientation = MediaQuery.of(context).orientation;
    AppOrientationManager.handleOrientationChange(orientation);
    super.didChangeMetrics();
  }
}
