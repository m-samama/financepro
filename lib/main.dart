import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:firebase_core/firebase_core.dart';
// import 'package:app_links/app_links.dart';
import 'dart:async';

import 'core/app_export.dart';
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
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Proceed without Firebase if not configured yet
    debugPrint('Firebase init skipped or failed: $e');
  }

  // 🚨 CRITICAL: Custom error handling - DO NOT REMOVE
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return CustomErrorWidget(
      errorDetails: details,
    );
  };
  // 🚨 CRITICAL: Device orientation lock - DO NOT REMOVE
  Future.wait([
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
  ]).then((value) {
    runApp(MyApp());
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final ThemeService _themeService = ThemeService();
  bool _isInitialized = false;
  // StreamSubscription? _linkSubscription;
  // final _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    _initializeTheme();
    try {
      EntitlementsService.instance.initialize();
      SubscriptionService.instance.initialize();
      ReferralService.instance.initialize();
    } catch (_) {}
    // _checkOnboarding(); // Temporarily disabled while designing onboarding
    // _initDeepLinks();
  }

  @override
  void dispose() {
    // _linkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeTheme() async {
    await _themeService.initializeTheme();
    if (mounted) {
      setState(() {
        _isInitialized = true;
      });
    }
  }

  // TODO: _checkOnboarding method commented out for testing - restore later for production persistence
  // Future<void> _checkOnboarding() async {
  //   try {
  //     final prefs = await SharedPreferences.getInstance();
  //     final seen = prefs.getBool('seen_onboarding') ?? false;
  //     if (mounted) {
  //       setState(() {
  //         _showOnboarding = !seen;
  //       });
  //     }
  //   } catch (_) {
  //     // Default to showing onboarding if prefs fail
  //     if (mounted) setState(() => _showOnboarding = true);
  //   }
  //   
  //   // For now, always show onboarding during testing
  //   if (mounted) {
  //     setState(() {
  //       _showOnboarding = true;
  //     });
  //   }
  // }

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
            // initialRoute: _showOnboarding ? AppRoutes.onboarding : AppRoutes.dashboard,
            // Force onboarding to show on every launch during design phase
            initialRoute: AppRoutes.onboarding,
          );
        },
      );
    });
  }
}
