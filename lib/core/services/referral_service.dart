import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// import 'package:firebase_dynamic_links/firebase_dynamic_links.dart'; // Deprecated - using custom URL approach
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import '../models/referral_models.dart';

class ReferralService {
  static final ReferralService _instance = ReferralService._internal();
  static ReferralService get instance => _instance;
  ReferralService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Stream subscriptions
  StreamSubscription<DocumentSnapshot>? _progressSubscription;
  
  // Current data cache
  final ValueNotifier<ReferralProgress?> _referralProgress = ValueNotifier(null);
  ValueListenable<ReferralProgress?> get referralProgress => _referralProgress;

  // Initialize the service
  void initialize() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  void _onAuthStateChanged(User? user) {
    _progressSubscription?.cancel();
    
    if (user != null) {
      _startListeningToProgress(user.uid);
    } else {
      _referralProgress.value = null;
    }
  }

  void _startListeningToProgress(String uid) {
    _progressSubscription = _firestore
        .collection('referralProgress')
        .doc(uid)
        .snapshots()
        .listen(
          _onProgressChanged,
          onError: (error) {
            debugPrint('ReferralService: Error listening to progress: $error');
          },
        );
  }

  void _onProgressChanged(DocumentSnapshot snapshot) {
    if (!snapshot.exists) {
      _referralProgress.value = ReferralProgress(userId: _auth.currentUser?.uid ?? '');
      return;
    }

    _referralProgress.value = ReferralProgress.fromFirestore(snapshot);
  }

  // Generate unique referral code
  String _generateReferralCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return List.generate(8, (index) => chars[random.nextInt(chars.length)]).join();
  }

  // Get or create referral code for current user
  Future<String?> getReferralCode() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      // Check if user already has a referral code
      final existingCode = await _firestore
          .collection('referralCodes')
          .where('userId', isEqualTo: user.uid)
          .where('isActive', isEqualTo: true)
          .limit(1)
          .get();

      if (existingCode.docs.isNotEmpty) {
        return existingCode.docs.first.id;
      }

      // Generate new code
      String newCode;
      bool codeExists = true;
      int attempts = 0;

      do {
        newCode = _generateReferralCode();
        final doc = await _firestore.collection('referralCodes').doc(newCode).get();
        codeExists = doc.exists;
        attempts++;
      } while (codeExists && attempts < 10);

      if (codeExists) {
        throw Exception('Unable to generate unique referral code');
      }

      // Save new referral code
      final referralCode = ReferralCode(
        code: newCode,
        userId: user.uid,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(days: 365)), // 1 year expiry
        utmParameters: {
          'utm_source': 'app_referral',
          'utm_medium': 'social',
          'utm_campaign': 'user_referral',
          'utm_content': user.uid,
        },
      );

      await _firestore
          .collection('referralCodes')
          .doc(newCode)
          .set(referralCode.toFirestore());

      return newCode;
    } catch (e) {
      debugPrint('ReferralService: Error getting referral code: $e');
      return null;
    }
  }

  // Generate referral link with UTM parameters
  Future<String?> generateReferralLink() async {
    try {
      final referralCode = await getReferralCode();
      if (referralCode == null) return null;

      // Create a direct URL with UTM parameters
      // In production, you'd use your app's landing page URL
      final baseUrl = 'https://financetrackerpro.app'; // Replace with your landing page
      final utm = {
        'utm_source': 'app_referral',
        'utm_medium': 'social',
        'utm_campaign': 'user_referral',
        'utm_content': _auth.currentUser?.uid ?? 'unknown',
        'ref': referralCode, // Our referral code parameter
      };

      final queryString = utm.entries
          .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
          .join('&');

      final fullUrl = '$baseUrl?$queryString';

      // For now, return the URL directly
      // In production, you might want to use a URL shortener service
      return fullUrl;
    } catch (e) {
      debugPrint('ReferralService: Error generating referral link: $e');
      return null;
    }
  }

  // Share referral link
  Future<void> shareReferralLink() async {
    try {
      final link = await generateReferralLink();
      if (link == null) {
        throw Exception('Unable to generate referral link');
      }

      final user = _auth.currentUser;
      final userName = user?.displayName ?? 'A friend';

      await Share.share(
        '$userName invited you to join FinanceTracker Pro! '
        'Take control of your finances and we both get Premium features. '
        'Download now: $link',
        subject: 'Join me on FinanceTracker Pro!',
      );

      // Track sharing event (optional analytics)
      await _trackReferralEvent('link_shared');

    } catch (e) {
      debugPrint('ReferralService: Error sharing referral link: $e');
      rethrow;
    }
  }

  // Process referral when new user signs up
  Future<void> processReferralSignup(String referralCode, String newUserId) async {
    try {
      // Verify referral code exists and is valid
      final codeDoc = await _firestore
          .collection('referralCodes')
          .doc(referralCode)
          .get();

      if (!codeDoc.exists) {
        debugPrint('ReferralService: Invalid referral code: $referralCode');
        return;
      }

      final referralCodeData = ReferralCode.fromFirestore(codeDoc);
      
      // Check if code is still active and not expired
      if (!referralCodeData.isActive || 
          (referralCodeData.expiresAt != null && 
           referralCodeData.expiresAt!.isBefore(DateTime.now()))) {
        debugPrint('ReferralService: Expired or inactive referral code: $referralCode');
        return;
      }

      // Check if user is trying to refer themselves
      if (referralCodeData.userId == newUserId) {
        debugPrint('ReferralService: User cannot refer themselves');
        return;
      }

      // Check if this user was already referred
      final existingUser = await _firestore
          .collection('users')
          .doc(newUserId)
          .get();

      if (existingUser.exists && existingUser.data()?['referredBy'] != null) {
        debugPrint('ReferralService: User already has referral attribution');
        return;
      }

      // Update new user with referral attribution
      await _firestore.collection('users').doc(newUserId).set({
        'referredBy': referralCodeData.userId,
        'referralCode': referralCode,
        'referralSignupDate': Timestamp.fromDate(DateTime.now()),
      }, SetOptions(merge: true));

      // Get new user info for activity record
      final newUserDoc = await _firestore.collection('users').doc(newUserId).get();
      final newUserData = newUserDoc.data() ?? {};
      
      // Create referral activity
      final activity = ReferralActivity(
        id: newUserId,
        referredUserId: newUserId,
        referredUserEmail: newUserData['email'] ?? '',
        signupDate: DateTime.now(),
        status: ReferralStatus.completed,
        userDisplayName: newUserData['displayName'],
      );

      // Update referrer's progress
      await _updateReferralProgress(referralCodeData.userId, activity);

      // Track successful referral
      await _trackReferralEvent('referral_completed', {
        'referrer_id': referralCodeData.userId,
        'referred_id': newUserId,
      });

    } catch (e) {
      debugPrint('ReferralService: Error processing referral signup: $e');
    }
  }

  // Update referral progress
  Future<void> _updateReferralProgress(String referrerId, ReferralActivity activity) async {
    final progressRef = _firestore.collection('referralProgress').doc(referrerId);

    await _firestore.runTransaction((transaction) async {
      final progressDoc = await transaction.get(progressRef);
      
      ReferralProgress currentProgress;
      if (progressDoc.exists) {
        currentProgress = ReferralProgress.fromFirestore(progressDoc);
      } else {
        currentProgress = ReferralProgress(userId: referrerId);
      }

      // Add new referral activity
      final updatedReferrals = List<ReferralActivity>.from(currentProgress.referrals);
      updatedReferrals.add(activity);

      // Calculate new totals
      final successfulCount = updatedReferrals
          .where((r) => r.status == ReferralStatus.completed)
          .length;

      // Check if reward should be earned
      ReferralRewardStatus rewardStatus = currentProgress.rewardStatus;
      DateTime? rewardEarnedAt = currentProgress.rewardEarnedAt;

      if (successfulCount >= currentProgress.targetReferrals && 
          currentProgress.rewardStatus == ReferralRewardStatus.pending) {
        rewardStatus = ReferralRewardStatus.earned;
        rewardEarnedAt = DateTime.now();
      }

      // Update progress
      final updatedProgress = ReferralProgress(
        userId: referrerId,
        referrals: updatedReferrals,
        totalSuccessfulReferrals: successfulCount,
        targetReferrals: currentProgress.targetReferrals,
        rewardStatus: rewardStatus,
        lastUpdated: DateTime.now(),
        rewardEarnedAt: rewardEarnedAt,
        rewardClaimedAt: currentProgress.rewardClaimedAt,
      );

      transaction.set(progressRef, updatedProgress.toFirestore());
    });
  }

  // Process first share bonus - grant first referral as a "thank you"
  Future<void> processFirstShareBonus() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // Check if user already has referrals
      final currentProgress = _referralProgress.value;
      if (currentProgress != null && currentProgress.totalSuccessfulReferrals > 0) {
        return; // User already has referrals, don't grant another
      }

      // Create a first share bonus activity
      final bonusActivity = ReferralActivity(
        id: 'first_share_bonus_${user.uid}',
        referredUserId: 'first_share_bonus',
        referredUserEmail: 'First Share Bonus',
        signupDate: DateTime.now(),
        status: ReferralStatus.completed,
        userDisplayName: 'Thank you for sharing! 🎉',
      );

      // Update referral progress
      await _updateReferralProgressWithBonus(user.uid, bonusActivity);

      // Track the bonus event
      await _trackReferralEvent('first_share_bonus_granted', {
        'user_id': user.uid,
      });

    } catch (e) {
      debugPrint('ReferralService: Error processing first share bonus: $e');
    }
  }

  // Update referral progress with bonus activity
  Future<void> _updateReferralProgressWithBonus(String userId, ReferralActivity activity) async {
    final progressRef = _firestore.collection('referralProgress').doc(userId);

    await _firestore.runTransaction((transaction) async {
      final progressDoc = await transaction.get(progressRef);
      
      ReferralProgress currentProgress;
      if (progressDoc.exists) {
        currentProgress = ReferralProgress.fromFirestore(progressDoc);
      } else {
        currentProgress = ReferralProgress(userId: userId);
      }

      // Check if first share bonus already granted
      final hasFirstShareBonus = currentProgress.referrals
          .any((r) => r.id.contains('first_share_bonus'));
      
      if (hasFirstShareBonus) {
        return; // Already granted, don't duplicate
      }

      // Add bonus activity
      final updatedReferrals = List<ReferralActivity>.from(currentProgress.referrals);
      updatedReferrals.add(activity);

      // Calculate new totals
      final successfulCount = updatedReferrals
          .where((r) => r.status == ReferralStatus.completed)
          .length;

      // Check if reward should be earned
      ReferralRewardStatus rewardStatus = currentProgress.rewardStatus;
      DateTime? rewardEarnedAt = currentProgress.rewardEarnedAt;

      if (successfulCount >= currentProgress.targetReferrals && 
          currentProgress.rewardStatus == ReferralRewardStatus.pending) {
        rewardStatus = ReferralRewardStatus.earned;
        rewardEarnedAt = DateTime.now();
      }

      // Update progress
      final updatedProgress = ReferralProgress(
        userId: userId,
        referrals: updatedReferrals,
        totalSuccessfulReferrals: successfulCount,
        targetReferrals: currentProgress.targetReferrals,
        rewardStatus: rewardStatus,
        lastUpdated: DateTime.now(),
        rewardEarnedAt: rewardEarnedAt,
        rewardClaimedAt: currentProgress.rewardClaimedAt,
      );

      transaction.set(progressRef, updatedProgress.toFirestore());
    });
  }

  // Claim referral reward (grant premium access)
  Future<bool> claimReferralReward() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final progress = _referralProgress.value;
      if (progress == null || !progress.canClaimReward) {
        return false;
      }

      // Update referral progress to claimed
      await _firestore.collection('referralProgress').doc(user.uid).update({
        'rewardStatus': ReferralRewardStatus.claimed.name,
        'rewardClaimedAt': Timestamp.fromDate(DateTime.now()),
      });

      // Grant premium access (6 months for referral reward)
      final expiresAt = DateTime.now().add(const Duration(days: 180)); // 6 months
      await _firestore.collection('users').doc(user.uid).set({
        'entitlements': {
          'referralReward': {
            'active': true,
            'grantedAt': Timestamp.fromDate(DateTime.now()),
            'expiresAt': Timestamp.fromDate(expiresAt),
            'reason': 'referral_reward',
          },
          'premiumUntil': Timestamp.fromDate(expiresAt),
        },
        'accountStatus': 'Premium Member (Referral Reward)',
      }, SetOptions(merge: true));

      // Track reward claim
      await _trackReferralEvent('reward_claimed');

      return true;
    } catch (e) {
      debugPrint('ReferralService: Error claiming referral reward: $e');
      return false;
    }
  }

  // Get current referral progress
  ReferralProgress? getCurrentProgress() {
    return _referralProgress.value;
  }

  // Track referral events (for analytics)
  Future<void> _trackReferralEvent(String eventName, [Map<String, dynamic>? parameters]) async {
    // Implement your analytics tracking here
    // For example, Firebase Analytics, Mixpanel, etc.
    debugPrint('ReferralService: Event tracked - $eventName: $parameters');
  }

  // Handle incoming referral link (from web or app-to-app)
  Future<void> handleReferralLink(Uri link) async {
    final String? referralCode = link.queryParameters['ref'];

    if (referralCode != null) {
      // Store referral code for when user completes signup
      await _storePendingReferral(referralCode);
    }
  }

  // Store pending referral for later processing
  Future<void> _storePendingReferral(String referralCode) async {
    // Store in local storage or shared preferences
    // This will be processed when user completes signup
    debugPrint('ReferralService: Stored pending referral code: $referralCode');
    // TODO: Implement local storage
  }

  // Dispose resources
  void dispose() {
    _progressSubscription?.cancel();
    _referralProgress.dispose();
  }
}
