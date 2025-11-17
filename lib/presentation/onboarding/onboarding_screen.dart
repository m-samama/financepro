import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:confetti/confetti.dart'; // ✅ RE-ENABLED

import '../../core/app_export.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with TickerProviderStateMixin {
  final PageController _controller = PageController();
  int _pageIndex = 0;
  // Mechanical dial tweening
  late AnimationController _dialController;
  double _dialAngle = 0.0; // current angle (radians)
  double _startAngle = 0.0; // animation start
  double _targetAngle = 0.0; // animation end
  static const _animDuration = Duration(milliseconds: 500);

  // ✅ RE-ENABLED: Celebration confetti
  final ConfettiController _confettiTop = ConfettiController(duration: const Duration(milliseconds: 1600));
  final ConfettiController _confettiBottom = ConfettiController(duration: const Duration(milliseconds: 1600));
  late AnimationController _flashController; // 0..1 fade-out

  void _onPageChanged(int index) {
    setState(() => _pageIndex = index);
    HapticFeedback.lightImpact();
    // Tween the dial to the next detent (0°, 120°, 240°)
    _startAngle = _dialAngle;
    _targetAngle = (index.clamp(0, 2)) * (120.0 * 3.1415926535 / 180.0);
    _dialController
      ..reset()
      ..forward();
  }

  /// ✅ RESTORED: Save onboarding completion to prevent showing again
  Future<void> _finish({bool celebrate = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('seen_onboarding', true);
      debugPrint('✅ Onboarding completion saved to SharedPreferences');
    } catch (e) {
      debugPrint('⚠️ Failed to save onboarding completion: $e');
      // Continue with navigation even if persistence fails
    }
    
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.dashboard,
      arguments: celebrate ? {'celebrate': true} : null,
    );
  }

  void _celebrateAndFinish() {
    HapticFeedback.heavyImpact();
    _confettiTop.play(); // ✅ RE-ENABLED
    _confettiBottom.play(); // ✅ RE-ENABLED
    _flashController.forward(from: 0);
    // Snap dial to 360° quickly
    _startAngle = _dialAngle;
    _targetAngle = (360.0 * 3.1415926535 / 180.0);
    _dialController
      ..duration = const Duration(milliseconds: 400)
      ..reset()
      ..forward();
    Future.delayed(const Duration(milliseconds: 850), () => _finish(celebrate: true));
  }

  @override
  void initState() {
    super.initState();
    _dialController = AnimationController(vsync: this, duration: _animDuration)
      ..addListener(() {
        setState(() {
          _dialAngle = _startAngle + (_targetAngle - _startAngle) * Curves.easeOutBack.transform(_dialController.value);
        });
      });
    _flashController = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  }

  @override
  void dispose() {
    _dialController.dispose();
    _flashController.dispose();
    _confettiTop.dispose(); // ✅ RE-ENABLED
    _confettiBottom.dispose(); // ✅ RE-ENABLED
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Base glossy gradient background
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.4, 1.0],
                  colors: [Color(0xFFBBD5E3), Color(0xFF70A1C0), Color(0xFF4F7FA2)],
                ),
              ),
            ),
          ),
          // Top glossy radial highlight
          Positioned(
            top: -80,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 220,
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topCenter,
                    radius: 0.9,
                    colors: [Color(0x38FFFFFF), Colors.transparent],
                  ),
                ),
              ),
            ),
          ),
          // Bottom glow behind dial
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 200,
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.bottomCenter,
                    radius: 0.8,
                    colors: [Color(0x1FFFFFFF), Colors.transparent],
                  ),
                ),
              ),
            ),
          ),
          // 🚀 HIGH-POWER CONFETTI: Shooting upward with maximum force
          Align(
            alignment: Alignment.bottomCenter,
            child: ConfettiWidget(
              confettiController: _confettiTop,
              blastDirectionality: BlastDirectionality.explosive, // Creates natural fan spread
              maxBlastForce: 100, // MAXIMUM blast force for highest reach
              minBlastForce: 50, // High minimum for consistent power
              emissionFrequency: 0.01, // Dense emission for fuller effect
              numberOfParticles: 80, // More particles for dramatic impact
              gravity: 0.1, // Very low gravity = stays airborne longer
              shouldLoop: false, // Single burst celebration
              colors: const [
                Colors.white,
                Color(0xFF70A1C0), // App blue
                Color(0xFFAADDD3), // App accent
                Colors.green,      // Success color
                Colors.orange,     // Warm accent
                Colors.pink,       // Celebration color
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConfettiWidget(
              confettiController: _confettiBottom,
              blastDirectionality: BlastDirectionality.explosive, // Creates natural fan spread
              maxBlastForce: 45, // Slightly different for layered effect
              minBlastForce: 35,
              emissionFrequency: 0.015, // Slightly different timing
              numberOfParticles: 75, // Slightly fewer for variety
              gravity: 0.1, // Slightly more gravity for variation
              shouldLoop: false,
              colors: const [
                Colors.white,
                Color(0xFF70A1C0),
                Color(0xFFAADDD3),
                Colors.blue,
                Colors.purple,
                Colors.yellow,
              ],
            ),
          ),
          // Screen flash overlay
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _flashController,
                builder: (context, child) {
                  final opacity = (1.0 - _flashController.value).clamp(0.0, 1.0);
                  return Opacity(
                    opacity: opacity,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.6,
                          colors: [Color(0x66FFFFFF), Colors.transparent],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          // Foreground content
          SafeArea(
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
                        title: 'Build Your Game Plan',
                        subtitle: 'Finance isn\'t luck, it\'s built. Let\'s build your blueprint together.',
                      ),
                      _OnboardingPage(
                        angle: _dialAngle,
                        title: 'Start Winning NOW!',
                        subtitle: 'Join others who have already unlocked their financial potential. Let\'s get started!',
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
                          onPressed: _celebrateAndFinish,
                          child: const Text('Skip'),
                        ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: () {
                          if (_pageIndex < 2) {
                            _controller.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                          } else {
                            HapticFeedback.mediumImpact();
                            _celebrateAndFinish();
                          }
                        },
                        child: Text(_pageIndex < 2 ? 'Next' : 'Unlock Your Future'), // ✅ Fixed typo
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 3.h),
              ],
            ),
          ),
        ],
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
            style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 20.sp, // ✅ Responsive sizing for dynamic scaling
              color: Color(0xFFF5F3EE),
              shadows: [
                Shadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
              ],
            ),
          ),
          SizedBox(height: 1.5.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
              color: Color(0xFFE9EEF3),
              fontSize: 16.sp, // ✅ Increased to 16.sp for even better readability
              height: 1.5, // ✅ Increased line height for better readability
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
  final double angle;
  const _LockDial({required this.angle});

  @override
  Widget build(BuildContext context) {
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
  }
}