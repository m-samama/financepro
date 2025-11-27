import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import 'core/app_export.dart';
import 'core/services/app_orientation_manager.dart';
import 'widgets/custom_error_widget.dart';
import 'firebase_options.dart';

/// Navigator observer for debugging navigation stack issues
class LoggingNavigatorObserver extends NavigatorObserver {
  final List<Route<dynamic>> _stack = [];

  @override
  void didPush(Route route, Route? previousRoute) {
    _stack.add(route);
    debugPrint('[Nav] didPush -> ${route.settings.name ?? route} | stack=${_stack.map((r)=>r.settings.name ?? r).toList()}');
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    _stack.remove(route);
    debugPrint('[Nav] didPop  -> ${route.settings.name ?? route} | stack=${_stack.map((r)=>r.settings.name ?? r).toList()}');
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (oldRoute != null) _stack.remove(oldRoute);
    if (newRoute != null) _stack.add(newRoute);
    debugPrint('[Nav] didReplace -> old=${oldRoute?.settings.name} new=${newRoute?.settings.name}');
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    _stack.remove(route);
    debugPrint('[Nav] didRemove -> ${route.settings.name}');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Add a small delay to ensure iOS is fully initialized
  await Future.delayed(const Duration(milliseconds: 100));
  
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('✅ Firebase initialized successfully');
    
    // Initialize Remote Config for feature flags
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(hours: 1), // Production: fetch once per hour
      ));
      
      // Set defaults
      await remoteConfig.setDefaults(const {
        'use_native_redemption_sheet': false, // Default to legacy behavior
      });
      
      // Fetch and activate
      await remoteConfig.fetchAndActivate();
      debugPrint('✅ Remote Config initialized and fetched');
      debugPrint('🎟️ use_native_redemption_sheet = ${remoteConfig.getBool('use_native_redemption_sheet')}');
    } catch (e) {
      debugPrint('⚠️ Remote Config init failed: $e');
      // App will use default values
    }
  } catch (e) {
    // Proceed without Firebase if not configured yet
    debugPrint('⚠️ Firebase init skipped or failed: $e');
  }

  // 🚨 CRITICAL: Custom error handling - DO NOT REMOVE
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return CustomErrorWidget(
      errorDetails: details,
    );
  };
  // 🔒 SECURITY: Set secure default orientation for financial app
  Future.wait([
    AppOrientationManager.setDefaultOrientation()
  ]).then((value) {
    runApp(MyApp());
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final ThemeService _themeService = ThemeService();
  bool _isInitialized = false;
  bool _showOnboarding = true; // Default to true until we check
  // StreamSubscription? _linkSubscription;
  // final _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeTheme(); // Now includes onboarding check
    _initializeServices(); // This is async but we don't await it to avoid blocking UI
    
    // 🧩 DEVELOPMENT ONLY: Uncomment to reset onboarding for testing
    // Ensures onboarding appears on next app launch
    // ⚠️ MUST be commented out before production release
    // _resetOnboardingFlag();
    
    // ✅ REMOVED: _checkOnboarding() now called inside _initializeTheme() to prevent race condition
    // _initDeepLinks();
  }
  
  /// Initialize services with error handling and delays
  Future<void> _initializeServices() async {
    try {
      // Add delay to ensure Firebase is ready
      await Future.delayed(const Duration(milliseconds: 200));
      
      debugPrint('🔧 Initializing EntitlementsService...');
      await EntitlementsService.instance.initialize();
      
      debugPrint('🔧 Initializing SubscriptionService...');
      SubscriptionService.instance.initialize(); // This returns void, not Future
      
      debugPrint('🔧 Initializing ReferralService...');
      ReferralService.instance.initialize(); // This returns void, not Future
      
      // Initialize Purchase Service
      debugPrint('🔧 Initializing PurchaseService...');
      await _initializePurchaseService();
      
      debugPrint('✅ All services initialized successfully');
    } catch (e) {
      debugPrint('⚠️ Service initialization error: $e');
      // Continue app execution even if services fail to initialize
    }
  }

  /// Initialize purchase service and check premium status
  Future<void> _initializePurchaseService() async {
    try {
      // Check Premium User
      await _checkPremium();
      
      // Initialize purchase services
      final purchaseService = PurchaseService.instance;
      
      // 🐛 FIX: Clear any stale promo state from previous session
      // This prevents "Promo applied" from showing without user input
      await purchaseService.clearPromoOffer();
      debugPrint('🎟️ Cleared promo state on app initialization');
      
      await purchaseService.loadProducts();
      purchaseService.startListeningPurchases();
      await purchaseService.restorePendingOfferRedemptionIfNeeded();
      
      debugPrint('✅ Purchase service initialized successfully');
    } catch (e) {
      debugPrint('⚠️ Purchase service initialization failed: $e');
      // Continue app execution even if purchase service fails
    }
  }

  /// Check premium status and initialize purchase products
  Future<void> _checkPremium() async {
    try {
      final purchaseService = PurchaseService.instance;
      await purchaseService.loadProducts();
      
      // Additional premium checks if needed
      debugPrint('🔍 Premium status checked');
    } catch (e) {
      debugPrint('⚠️ Premium check failed: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // _linkSubscription?.cancel();
    super.dispose();
  }

  /// Monitor app lifecycle changes for security
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // App came to foreground - ensure secure orientation
        AppOrientationManager.setDefaultOrientation();
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // App going to background - maintain security
        break;
      case AppLifecycleState.inactive:
        // App is inactive - keep current orientation settings
        break;
      case AppLifecycleState.hidden:
        // App is hidden - maintain security posture
        break;
    }
  }

  Future<void> _initializeTheme() async {
    await _themeService.initializeTheme();
    // ✅ FIX: Wait for onboarding check to complete BEFORE showing app
    await _checkOnboarding();
    if (mounted) {
      setState(() {
        _isInitialized = true;
      });
    }
  }

  /// ✅ RESTORED: Check if user has completed onboarding before
  Future<void> _checkOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool('seen_onboarding') ?? false;
      if (mounted) {
        setState(() {
          _showOnboarding = !seen; // Show onboarding if NOT seen before
        });
      }
    } catch (e) {
      // Default to showing onboarding if prefs fail
      debugPrint('SharedPreferences error: $e');
      if (mounted) setState(() => _showOnboarding = true);
    }
  }

  /// 🧩 DEVELOPER UTILITY: Reset onboarding flag for testing
  /// WARNING: Keep commented out in production builds
  /// 
  /// This helper allows developers and QA to re-test the onboarding flow
  /// without needing to uninstall/reinstall the app.
  /// 
  /// Usage: Uncomment the call in initState(), restart app, then re-comment.
  Future<void> _resetOnboardingFlag() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('seen_onboarding');
      debugPrint('🧹 Onboarding flag reset - app will show onboarding on next launch');
    } catch (e) {
      debugPrint('⚠️ Failed to reset onboarding flag: $e');
    }
  }

  // void _initDeepLinks() {
  //   // Handle app launch from deep link
  //   _appLinks.getInitialAppLink().then((Uri? uri) {
  //     if (uri != null) {
  //       _handleDeepLink(uri.toString());
  //     }
  //   });

  //   // Handle deep links when app is already running
  //   _linkSubscription = _appLinks.uriLinkStream.listen((Uri? uri) {
  //     if (uri != null) {
  //       _handleDeepLink(uri.toString());
  //     }
  //   }, onError: (err) {
  //     print('Deep link error: $err');
  //   });
  // }

  // void _handleDeepLink(String link) {
  //   print('Received deep link: $link');
    
  //   if (link.contains('reset-password')) {
  //     // Navigate to password reset screen or show dialog
  //     // For now, we'll just show a snackbar
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(
  //           content: Text('Password reset link received. Please check your email for the reset link.'),
  //           backgroundColor: AppTheme.getSuccessColor(),
  //           duration: Duration(seconds: 4),
  //         );
  //       }
  //     }
  //   }
  // }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return MaterialApp(
        title: 'financetracker_pro',
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    return Sizer(builder: (context, orientation, screenType) {
      return ListenableBuilder(
        listenable: _themeService,
        builder: (context, child) {
          return MaterialApp(
            title: 'financetracker_pro',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _themeService.themeMode,
            navigatorKey: AppNavigator.key,
            navigatorObservers: [LoggingNavigatorObserver()],
            // 🚨 CRITICAL: NEVER REMOVE OR MODIFY
            builder: (context, child) {
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(1.0),
                ),
                child: child!,
              );
            },
            // 🚨 END CRITICAL SECTION
            debugShowCheckedModeBanner: false,
            routes: AppRoutes.routes,
            // ✅ FIXED: Show onboarding only if user hasn't seen it before
            initialRoute: _showOnboarding ? AppRoutes.onboarding : AppRoutes.dashboard,
          );
        },
      );
    });
  }
}