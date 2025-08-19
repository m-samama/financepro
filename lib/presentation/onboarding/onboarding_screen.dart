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

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _pageIndex = 0;

  void _onPageChanged(int index) {
    setState(() => _pageIndex = index);
    HapticFeedback.lightImpact();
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
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: _onPageChanged,
                children: const [
                  _OnboardingPage(
                    title: 'Welcome to ProsperPro',
                    subtitle: 'We\'re glad you\'re here. Your journey to financial confidence starts now.',
                  ),
                  _OnboardingPage(
                    title: 'Easy Steps',
                    subtitle: 'Finance isn\'t luck—it\'s built. Let\'s build your blueprint together.',
                  ),
                  _OnboardingPage(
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
  const _OnboardingPage({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _LockDial(),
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

class _LockDial extends StatefulWidget {
  @override
  State<_LockDial> createState() => _LockDialState();
}

class _LockDialState extends State<_LockDial> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Try to listen to nearest PageView via PageController if available
    // Fallback: animate a gentle idle rotation
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = AppTheme.lightTheme.colorScheme.primary;
    return SizedBox(
      width: 50.w,
      height: 50.w,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 0),
        duration: const Duration(milliseconds: 300),
        builder: (context, value, child) {
          // Static for now; we will hook into PageView later for rotation
          return Container(
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Transform.rotate(
                angle: 0,
                child: Icon(Icons.lock, size: 32.sp, color: color),
              ),
            ),
          );
        },
      ),
    );
  }
}


