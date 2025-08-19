import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_export.dart';
import '../../routes/app_routes.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  final PageController _controller = PageController();
  int _pageIndex = 0;
  // Mechanical dial tweening
  late AnimationController _dialController;
  Animation<double>? _dialAnimation;
  double _dialAngle = 0.0; // radians

  void _onPageChanged(int index) {
    setState(() => _pageIndex = index);
    HapticFeedback.lightImpact();
    // Tween the dial to the next detent (0°, 120°, 240°)
    final double target = (index.clamp(0, 2)) * (120.0 * 3.1415926535 / 180.0);
    _dialAnimation = Tween<double>(begin: _dialAngle, end: target)
        .animate(CurvedAnimation(parent: _dialController, curve: Curves.easeOutBack));
    _dialController
      ..reset()
      ..addListener(() {
        setState(() {
          _dialAngle = _dialAnimation!.value;
        });
      })
      ..forward();
  }

  void _finish() {
    () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('seen_onboarding', true);
      } catch (_) {}
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    }();
  }

  @override
  Widget build(BuildContext context) {
    // Ensure controller exists
    _dialController = _dialController
        ?? AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: _onPageChanged,
                children: [
                  _OnboardingPage(
                    angle: _dialAngle,
                    title: 'Welcome to ProsperPro',
                    subtitle: 'We\'re glad you\'re here. Your journey to financial confidence starts now.',
                  ),
                  _OnboardingPage(
                    angle: _dialAngle,
                    title: 'Easy Steps',
                    subtitle: 'Finance isn\'t luck—it\'s built. Let\'s build your blueprint together.',
                  ),
                  _OnboardingPage(
                    angle: _dialAngle,
                    title: 'Your First Win',
                    subtitle: 'You\'ve unlocked a reward just for joining. Let\'s get started!',
                  ),
                ],
              ),
            ),
            SizedBox(height: 2.h),
            _DotsIndicator(current: _pageIndex, count: 3),
            SizedBox(height: 2.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 6.w),
              child: Row(
                children: [
                  if (_pageIndex < 2)
                    TextButton(
                      onPressed: _finish,
                      child: const Text('Skip'),
                    ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () {
                      if (_pageIndex < 2) {
                        _controller.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                      } else {
                        HapticFeedback.mediumImpact();
                        _finish();
                      }
                    },
                    child: Text(_pageIndex < 2 ? 'Next' : 'Get Started'),
                  ),
                ],
              ),
            ),
            SizedBox(height: 3.h),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final double angle;
  const _OnboardingPage({required this.title, required this.subtitle, required this.angle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _LockDial(angle: angle),
          SizedBox(height: 4.h),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 1.5.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  final int current;
  final int count;
  const _DotsIndicator({required this.current, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final bool active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: EdgeInsets.symmetric(horizontal: 1.2.w),
          width: active ? 16 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active
                ? AppTheme.lightTheme.colorScheme.primary
                : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(8),
          ),
        );
      }),
    );
  }
}

class _LockDial extends StatelessWidget {
  final PageController? controller;
  const _LockDial({this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller ?? kAlwaysDismissedAnimation,
      builder: (context, child) {
        final double page = (controller?.page ?? 0.0).clamp(0.0, 2.0);
        final double angle = page * (120.0 * 3.1415926535 / 180.0);
        return SizedBox(
          width: 70.w,
          height: 40.h,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                bottom: -24,
                child: Transform.rotate(
                  angle: angle,
                  child: Image.asset(
                    'assets/images/lock_dial.png',
                    width: 60.w,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}


