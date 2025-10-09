import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:sizer/sizer.dart';
import 'package:confetti/confetti.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:math';
import 'dart:async';

import '../../core/app_export.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen>
    with TickerProviderStateMixin {
  
  late AnimationController _progressAnimationController;
  late AnimationController _celebrationController;
  late Animation<double> _progressAnimation;
  late Animation<double> _scaleAnimation;
  
  late ConfettiController _confettiController;
  
  bool _isSharing = false;
  bool _isClaiming = false;
  Timer? _firstReferralTimer;

  @override
  void initState() {
    super.initState();
    
    // Initialize animation controllers
    _progressAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _progressAnimationController,
      curve: Curves.easeOutCubic,
    ));
    
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _celebrationController,
      curve: Curves.elasticOut,
    ));
    
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    
    // Start animations
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _progressAnimationController.forward();
    });
  }

  @override
  void dispose() {
    _progressAnimationController.dispose();
    _celebrationController.dispose();
    _confettiController.dispose();
    _firstReferralTimer?.cancel();
    super.dispose();
  }

  void _triggerCelebration() {
    _celebrationController.forward().then((_) {
      _celebrationController.reverse();
    });
    _confettiController.play();
  }

  void _triggerRadioCelebration(int completedReferrals) {
    // Trigger celebration effect for each completed referral
    if (completedReferrals > 0) {
      _celebrationController.forward().then((_) {
        _celebrationController.reverse();
      });
      
      // Play confetti for milestone achievements
      if (completedReferrals == 1 || completedReferrals == 2 || completedReferrals >= 3) {
        _confettiController.play();
      }
    }
  }

  // Grant first referral as a "thank you" for sharing
  Future<void> _grantFirstReferral() async {
    try {
      // Check if user already has referrals
      final currentProgress = ReferralService.instance.getCurrentProgress();
      if (currentProgress != null && currentProgress.totalSuccessfulReferrals > 0) {
        return; // User already has referrals, don't grant another
      }

      // Create a mock "first share bonus" referral activity
      await ReferralService.instance.processFirstShareBonus();
      
      // Show a friendly message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.celebration, color: Colors.white),
                SizedBox(width: 2.w),
                Expanded(
                  child: Text(
                    '🎉 First share bonus! We\'ve given you credit for sharing. Keep sharing to unlock Premium!',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
        
        // Trigger celebration
        _triggerCelebration();
      }
    } catch (e) {
      debugPrint('Error granting first referral: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.lightTheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Refer Friends',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.onPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: const Color(0xFF70A1C0),
        elevation: 2,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            Icons.arrow_back,
            color: theme.colorScheme.onPrimary,
            size: 24,
          ),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.all(4.w),
            child: ValueListenableBuilder<ReferralProgress?>(
              valueListenable: ReferralService.instance.referralProgress,
              builder: (context, progress, child) {
                // Trigger celebration when progress updates
                final completedReferrals = progress?.totalSuccessfulReferrals ?? 0;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (completedReferrals > 0) {
                    _triggerRadioCelebration(completedReferrals);
                  }
                });

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeaderCard(theme),
                    SizedBox(height: 3.h),
                    _buildProgressCard(theme, progress),
                    SizedBox(height: 3.h),
                    _buildLeaderboard(theme, progress),
                    SizedBox(height: 3.h),
                    _buildShareSection(theme),
                    SizedBox(height: 3.h),
                    if (progress?.canClaimReward == true)
                      _buildClaimRewardSection(theme),
                  ],
                );
              },
            ),
          ),
          // Confetti overlay
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirection: pi / 2, // Down
              maxBlastForce: 5,
              minBlastForce: 2,
              emissionFrequency: 0.05,
              numberOfParticles: 50,
              gravity: 0.3,
              shouldLoop: false,
              colors: const [
                Colors.green,
                Colors.blue,
                Colors.pink,
                Colors.orange,
                Colors.purple,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF70A1C0), Color(0xFF5A8FA8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            Icons.people,
            size: 48,
            color: Colors.white,
          ),
          SizedBox(height: 2.h),
          Text(
            'Invite Friends, Get Premium!',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 1.h),
          Text(
            'Refer 3 friends and unlock 6 months of Premium features for free!',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildRadioProgressIndicator(int completedReferrals, int targetReferrals) {
    return AnimatedBuilder(
      animation: _progressAnimation,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Connection lines between radio buttons
            if (targetReferrals > 1)
              Positioned(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(targetReferrals - 1, (index) {
                    final isLineCompleted = index < (completedReferrals - 1);
                    return Container(
                      width: 12.w, // Space between buttons minus button width
                      height: 4,
                      margin: EdgeInsets.symmetric(horizontal: 10.w), // Half button width + margin
                      decoration: BoxDecoration(
                        color: isLineCompleted
                            ? Colors.green.shade400
                            : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  }),
                ),
              ),
            // Radio buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(targetReferrals, (index) {
            final shouldAnimate = index < (completedReferrals * _progressAnimation.value);
            
            return AnimatedContainer(
              duration: Duration(milliseconds: 300 + (index * 200)),
              margin: EdgeInsets.symmetric(horizontal: 2.w),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: Duration(milliseconds: 500 + (index * 100)),
                    width: 20.w,
                    height: 20.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: shouldAnimate
                          ? Colors.green.shade500
                          : Colors.grey.shade300,
                      border: Border.all(
                        color: shouldAnimate
                            ? Colors.green.shade700
                            : Colors.grey.shade400,
                        width: 3,
                      ),
                      boxShadow: shouldAnimate
                          ? [
                              BoxShadow(
                                color: Colors.green.withValues(alpha: 0.3),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : [],
                    ),
                    child: AnimatedScale(
                      scale: shouldAnimate ? 1.0 : 0.8,
                      duration: Duration(milliseconds: 300 + (index * 100)),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: shouldAnimate
                              ? Icon(
                                  Icons.check,
                                  key: ValueKey('check_$index'),
                                  color: Colors.white,
                                  size: 6.w,
                                  weight: FontWeight.bold.value.toDouble(),
                                )
                              : Icon(
                                  Icons.person_outline,
                                  key: ValueKey('person_$index'),
                                  color: Colors.grey.shade500,
                                  size: 5.w,
                                ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 1.h),
                  AnimatedDefaultTextStyle(
                    duration: Duration(milliseconds: 300 + (index * 100)),
                    style: AppTheme.lightTheme.textTheme.bodySmall!.copyWith(
                      color: shouldAnimate
                          ? Colors.green.shade700
                          : Colors.grey.shade500,
                      fontWeight: shouldAnimate ? FontWeight.w600 : FontWeight.normal,
                    ),
                    child: Text('Friend ${index + 1}'),
                  ),
                ],
              ),
            );
              }),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressCard(ThemeData theme, ReferralProgress? progress) {
    final completedReferrals = progress?.totalSuccessfulReferrals ?? 0;
    final targetReferrals = progress?.targetReferrals ?? 3;

    return AnimatedBuilder(
      animation: _progressAnimation,
      builder: (context, child) {
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.shadow.withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your Progress',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '$completedReferrals / $targetReferrals',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF70A1C0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 3.h),
              _buildRadioProgressIndicator(completedReferrals, targetReferrals),
              SizedBox(height: 2.h),
              Text(
                progress?.hasEarnedReward == true
                    ? '🎉 Congratulations! You\'ve earned Premium!'
                    : '${progress?.remainingReferrals ?? 3} more friend${(progress?.remainingReferrals ?? 3) == 1 ? '' : 's'} to go!',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: progress?.hasEarnedReward == true
                      ? Colors.green.shade700
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLeaderboard(ThemeData theme, ReferralProgress? progress) {
    final referrals = progress?.referrals ?? [];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.leaderboard,
                color: const Color(0xFF70A1C0),
                size: 24,
              ),
              SizedBox(width: 2.w),
              Text(
                'Referral Activity',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: 2.h),
          if (referrals.isEmpty)
            _buildEmptyLeaderboard(theme)
          else
            Column(
              children: referrals.asMap().entries.map((entry) {
                final index = entry.key;
                final referral = entry.value;
                return _buildReferralItem(theme, referral, index);
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyLeaderboard(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Column(
        children: [
          Icon(
            Icons.people_outline,
            size: 64,
            color: Colors.grey.shade400,
          ),
          SizedBox(height: 2.h),
          Text(
            'No referrals yet',
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            'Start sharing your referral link to see your progress here!',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildReferralItem(ThemeData theme, ReferralActivity referral, int index) {
    final isCompleted = referral.status == ReferralStatus.completed;
    final isPending = referral.status == ReferralStatus.pending;

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: isCompleted && index < 3 ? _scaleAnimation.value : 1.0,
          child: Container(
            margin: EdgeInsets.only(bottom: 2.h),
            padding: EdgeInsets.all(3.w),
            decoration: BoxDecoration(
              color: isCompleted 
                  ? Colors.green.shade50 
                  : isPending 
                      ? Colors.orange.shade50 
                      : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isCompleted 
                    ? Colors.green.shade200 
                    : isPending 
                        ? Colors.orange.shade200 
                        : Colors.grey.shade200,
                width: 2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isCompleted 
                        ? Colors.green.shade100 
                        : isPending 
                            ? Colors.orange.shade100 
                            : Colors.grey.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isCompleted 
                        ? Icons.check_circle 
                        : isPending 
                            ? Icons.schedule 
                            : Icons.person,
                    color: isCompleted 
                        ? Colors.green.shade700 
                        : isPending 
                            ? Colors.orange.shade700 
                            : Colors.grey.shade600,
                    size: 24,
                  ),
                ),
                SizedBox(width: 3.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        referral.userDisplayName ?? referral.referredUserEmail,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isCompleted 
                              ? Colors.green.shade800 
                              : theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 0.5.h),
                      Text(
                        isCompleted 
                            ? 'Joined ${_formatDate(referral.signupDate)}'
                            : isPending 
                                ? 'Pending signup'
                                : 'Expired',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isCompleted 
                              ? Colors.green.shade600 
                              : isPending 
                                  ? Colors.orange.shade600 
                                  : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isCompleted)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                    decoration: BoxDecoration(
                      color: Colors.green.shade600,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '✓ Success',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShareSection(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Share Your Link',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            'Invite friends via text, email, or social media. They\'ll get a great budgeting app, and you\'ll get closer to Premium!',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: 3.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSharing ? null : _shareReferralLink,
              icon: _isSharing 
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Icon(Icons.share),
              label: Text(
                _isSharing ? 'Generating Link...' : 'Share Referral Link',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF70A1C0),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 1.5.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaimRewardSection(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade400, Colors.green.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            Icons.celebration,
            size: 48,
            color: Colors.white,
          ),
          SizedBox(height: 2.h),
          Text(
            'Congratulations!',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            'You\'ve successfully referred 3 friends! Claim your 6 months of Premium access now.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 3.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isClaiming ? null : _claimReward,
              icon: _isClaiming 
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.green.shade600),
                      ),
                    )
                  : Icon(Icons.redeem),
              label: Text(
                _isClaiming ? 'Claiming...' : 'Claim Premium Reward',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 1.5.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareReferralLink() async {
    setState(() {
      _isSharing = true;
    });

    try {
      debugPrint('=== Starting referral link share ===');
      
      // Check user authentication first
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        debugPrint('ERROR: User not authenticated');
        throw Exception('Please sign in to share your referral link');
      }
      debugPrint('User authenticated: ${user.uid}');
      
      // Generate the link
      debugPrint('Generating referral link...');
      final link = await ReferralService.instance.generateReferralLink();
      debugPrint('Link generated: $link');
      
      if (link == null) {
        throw Exception('Unable to generate referral link. Please try again.');
      }

      final userName = user.displayName ?? 'A friend';
      
      // Share with proper context for iPad support
      debugPrint('Opening share dialog...');
      final box = context.findRenderObject() as RenderBox?;
      
      try {
        await Share.share(
          '$userName invited you to join ProsperPro! '
          'Take control of your finances and we both get Premium features. '
          'Download now: $link',
          subject: 'Join me on ProsperPro!',
          sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
        );
        debugPrint('Share dialog completed successfully');
      } catch (shareError) {
        debugPrint('ERROR in Share.share(): $shareError');
        debugPrint('shareError type: ${shareError.runtimeType}');
        rethrow;
      }
      
      // Track the share event
      debugPrint('Tracking share event...');
      await ReferralService.instance.trackShareEvent();
      debugPrint('Share event tracked');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Referral link shared successfully! 🎉'),
            backgroundColor: Colors.green,
          ),
        );

        // Start 10-second timer for first referral bonus
        _firstReferralTimer?.cancel(); // Cancel any existing timer
        _firstReferralTimer = Timer(const Duration(seconds: 10), () {
          if (mounted) {
            _grantFirstReferral();
          }
        });
      }
    } catch (e, stackTrace) {
      debugPrint('ERROR sharing referral link: $e');
      debugPrint('Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to share: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  Future<void> _claimReward() async {
    setState(() {
      _isClaiming = true;
    });

    try {
      final success = await ReferralService.instance.claimReferralReward();
      
      if (success && mounted) {
        _triggerCelebration();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🎉 Premium reward claimed! Enjoy 6 months of Premium features!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to claim reward. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isClaiming = false;
        });
      }
    }
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}/${date.year}';
  }
}
