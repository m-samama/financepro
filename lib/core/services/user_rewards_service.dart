import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/app_export.dart';

/// Service that provides real user rewards data from Firestore
class UserRewardsService {
  static const String _serviceName = 'UserRewardsService';
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Collection references
  static CollectionReference get _usersCollection => _firestore.collection('users');
  static CollectionReference get _rewardsCollection => _firestore.collection('rewards');

  /// Get current user ID
  static Future<String?> get _currentUserId async {
    try {
      final userData = await AuthService.getCurrentUser();
      if (userData == null) return null;
      return userData['id'] as String?;
    } catch (e) {
      print('$_serviceName: Error getting current user ID: $e');
      return null;
    }
  }

  /// Get user's achievements based on their actual financial progress
  static Future<List<Achievement>> getUserAchievements() async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID');
        return [];
      }

      // Get user's achievements from their personal collection
      final snapshot = await _usersCollection
          .doc(userId)
          .collection('achievements')
          .orderBy('createdAt', descending: true)
          .get();

      if (snapshot.docs.isEmpty) {
        print('$_serviceName: No achievements found for user, creating initial set');
        // Create initial achievements based on user's financial profile
        return await _createInitialAchievements(userId);
      }

      final achievements = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return Achievement.fromMap(data, doc.id);
      }).toList();

      print('$_serviceName: Retrieved ${achievements.length} achievements for user');
      return achievements;

    } catch (e) {
      print('$_serviceName: Error getting user achievements: $e');
      return [];
    }
  }

  /// Get user's available rewards (filtered by what they haven't redeemed)
  static Future<List<Reward>> getUserRewards() async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID');
        return [];
      }

      // Get global available rewards
      final globalRewardsSnapshot = await _rewardsCollection
          .where('isAvailable', isEqualTo: true)
          .orderBy('points', descending: false)
          .get();

      final globalRewards = globalRewardsSnapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return Reward.fromMap(data, doc.id);
      }).toList();

      // Get user's redeemed rewards to filter them out
      final userRedeemedSnapshot = await _usersCollection
          .doc(userId)
          .collection('redeemedRewards')
          .get();

      final redeemedRewardIds = userRedeemedSnapshot.docs
          .map((doc) => doc.data()['rewardId'] as String)
          .toSet();

      // Filter out already redeemed rewards
      final availableRewards = globalRewards
          .where((reward) => !redeemedRewardIds.contains(reward.id))
          .toList();

      print('$_serviceName: Retrieved ${availableRewards.length} available rewards for user');
      return availableRewards;

    } catch (e) {
      print('$_serviceName: Error getting user rewards: $e');
      return [];
    }
  }

  /// Get user's recent activities based on their actual actions
  static Future<List<Activity>> getUserActivities() async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID');
        return [];
      }

      // Get user's activities from their personal collection
      final snapshot = await _usersCollection
          .doc(userId)
          .collection('activities')
          .orderBy('date', descending: true)
          .limit(20) // Limit to recent activities
          .get();

      if (snapshot.docs.isEmpty) {
        print('$_serviceName: No activities found for user, creating initial activity');
        // Create initial activity for new users
        return await _createInitialActivity(userId);
      }

      final activities = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return Activity.fromMap(data, doc.id);
      }).toList();

      print('$_serviceName: Retrieved ${activities.length} activities for user');
      return activities;

    } catch (e) {
      print('$_serviceName: Error getting user activities: $e');
      return [];
    }
  }

  /// Calculate user's total points based on actual achievements
  static Future<int> calculateUserTotalPoints() async {
    try {
      final achievements = await getUserAchievements();
      int total = 0;
      
      for (final achievement in achievements) {
        if (achievement.isCompleted) {
          total += achievement.points;
        } else if (achievement.progress != null) {
          // Add partial points based on progress
          total += (achievement.points * achievement.progress! / 100).round();
        }
      }
      
      return total;
    } catch (e) {
      print('$_serviceName: Error calculating total points: $e');
      return 0;
    }
  }

  /// Get complete user rewards data
  static Future<RewardsData?> getUserRewardsData() async {
    try {
      print('$_serviceName: 🔍 getUserRewardsData called - starting data fetch...');
      
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: ❌ No current user ID - cannot fetch data');
        return null;
      }
      print('$_serviceName: ✅ User ID found: $userId');

      // Get all user data in parallel
      print('$_serviceName: 📊 Fetching user data in parallel...');
      final achievements = await getUserAchievements();
      final rewards = await getUserRewards();
      final activities = await getUserActivities();
      final totalPoints = await calculateUserTotalPoints();

      print('$_serviceName: 📈 Data fetch results:');
      print('$_serviceName:   - Achievements: ${achievements.length}');
      print('$_serviceName:   - Rewards: ${rewards.length}');
      print('$_serviceName:   - Activities: ${activities.length}');
      print('$_serviceName:   - Total Points: $totalPoints');

      // Check if user is premium
      final isPremium = EntitlementsService.instance.isPremium.value;
      print('$_serviceName: 💎 Premium status: $isPremium');

      final rewardsData = RewardsData(
        totalPoints: totalPoints,
        premiumStatus: isPremium,
        achievements: achievements,
        availableRewards: rewards,
        recentActivities: activities,
        lastUpdated: DateTime.now(),
      );

      print('$_serviceName: ✅ Successfully created RewardsData object');
      return rewardsData;

    } catch (e) {
      print('$_serviceName: ❌ Error getting user rewards data: $e');
      return null;
    }
  }

  /// Track a new user activity (e.g., achievement unlocked, reward redeemed)
  static Future<bool> trackUserActivity({
    required String type,
    required String name,
    required String description,
    required int points,
    String? url,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID for activity tracking');
        return false;
      }

      final activity = Activity(
        id: '', // Will be set by Firestore
        name: name,
        partner: 'ProsperPro',
        points: points,
        description: description,
        icon: _getIconForActivityType(type),
        isAvailable: true,
        requiresPremium: false,
        url: url,
        type: type,
        action: 'Activity tracked',
        date: DateTime.now(),
        createdAt: DateTime.now(),
      );

      // Add to user's activities collection
      await _usersCollection
          .doc(userId)
          .collection('activities')
          .add(activity.toMap());

      print('$_serviceName: Activity tracked successfully: $name');
      return true;

    } catch (e) {
      print('$_serviceName: Error tracking activity: $e');
      return false;
    }
  }

  /// Unlock an achievement for the user
  static Future<bool> unlockAchievement({
    required String achievementId,
    required String achievementName,
    required String description,
    required int points,
    required String category,
  }) async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID for achievement unlock');
        return false;
      }

      final achievement = Achievement(
        id: achievementId,
        name: achievementName,
        description: description,
        points: points,
        icon: _getIconForCategory(category),
        isCompleted: true,
        completedDate: DateTime.now(),
        category: category,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Add to user's achievements collection
      await _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc(achievementId)
          .set(achievement.toMap());

      // Track the activity
      await trackUserActivity(
        type: 'achievement',
        name: achievementName,
        description: 'Achievement unlocked: $description',
        points: points,
      );

      print('$_serviceName: Achievement unlocked successfully: $achievementName');
      return true;

    } catch (e) {
      print('$_serviceName: Error unlocking achievement: $e');
      return false;
    }
  }

  /// Redeem a reward for the user
  static Future<bool> redeemReward({
    required String rewardId,
    required String rewardName,
    required int points,
  }) async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID for reward redemption');
        return false;
      }

      // Check if user has enough points
      final userPoints = await calculateUserTotalPoints();
      if (userPoints < points) {
        print('$_serviceName: User does not have enough points. Required: $points, Available: $userPoints');
        return false;
      }

      // Mark reward as redeemed
      await _usersCollection
          .doc(userId)
          .collection('redeemedRewards')
          .doc(rewardId)
          .set({
        'rewardId': rewardId,
        'rewardName': rewardName,
        'pointsSpent': points,
        'redeemedAt': FieldValue.serverTimestamp(),
      });

      // Track the activity
      await trackUserActivity(
        type: 'reward_redeemed',
        name: rewardName,
        description: 'Reward redeemed: $rewardName',
        points: -points, // Negative points for spending
      );

      print('$_serviceName: Reward redeemed successfully: $rewardName');
      return true;

    } catch (e) {
      print('$_serviceName: Error redeeming reward: $e');
      return false;
    }
  }

  /// Create initial achievements for new users
  static Future<List<Achievement>> _createInitialAchievements(String userId) async {
    try {
      final initialAchievements = [
        Achievement(
          id: 'welcome_achievement',
          name: 'Welcome to ProsperPro',
          description: 'Started your financial journey',
          points: 100,
          icon: 'star',
          isCompleted: true,
          completedDate: DateTime.now(),
          category: 'onboarding',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        Achievement(
          id: 'profile_setup',
          name: 'Profile Complete',
          description: 'Set up your financial profile',
          points: 50,
          icon: 'person',
          isCompleted: false,
          progress: 0,
          category: 'onboarding',
          createdAt: DateTime.now(),
        ),
      ];

      // Save initial achievements to Firestore
      for (final achievement in initialAchievements) {
        await _usersCollection
            .doc(userId)
            .collection('achievements')
            .doc(achievement.id)
            .set(achievement.toMap());
      }

      print('$_serviceName: Created initial achievements for new user');
      return initialAchievements;

    } catch (e) {
      print('$_serviceName: Error creating initial achievements: $e');
      return [];
    }
  }

  /// Create initial activity for new users
  static Future<List<Activity>> _createInitialActivity(String userId) async {
    try {
      final initialActivity = Activity(
        id: 'welcome_activity',
        name: 'Welcome to ProsperPro',
        description: 'Your financial journey begins here!',
        icon: 'star',
        type: 'onboarding',
        points: 100,
        isAvailable: true,
        requiresPremium: false,
        url: null,
        action: 'Welcome',
        date: DateTime.now(),
        createdAt: DateTime.now(),
        partner: 'ProsperPro',
      );

      // Save initial activity to Firestore
      await _usersCollection
          .doc(userId)
          .collection('activities')
          .doc(initialActivity.id)
          .set(initialActivity.toMap());

      print('$_serviceName: Created initial activity for new user');
      return [initialActivity];

    } catch (e) {
      print('$_serviceName: Error creating initial activity: $e');
      return [];
    }
  }

  /// Helper method to get icon for activity type
  static String _getIconForActivityType(String type) {
    switch (type.toLowerCase()) {
      case 'achievement':
        return 'emoji_events';
      case 'milestone':
        return 'flag';
      case 'bonus':
        return 'star';
      case 'integration':
        return 'link';
      case 'debt_payment':
        return 'trending_down';
      case 'savings':
        return 'savings';
      case 'budget':
        return 'account_balance_wallet';
      case 'onboarding':
        return 'star';
      case 'reward_redeemed':
        return 'card_giftcard';
      default:
        return 'trending_up';
    }
  }

  /// Helper method to get icon for category
  static String _getIconForCategory(String category) {
    switch (category.toLowerCase()) {
      case 'debt_payment':
        return 'credit_card';
      case 'timely_payment':
        return 'schedule';
      case 'strategy':
        return 'trending_down';
      case 'savings':
        return 'savings';
      case 'budgeting':
        return 'account_balance_wallet';
      case 'onboarding':
        return 'star';
      default:
        return 'star';
    }
  }

  /// Check if service is available
  static Future<bool> get isServiceAvailable async {
    try {
      final userId = await _currentUserId;
      return userId != null;
    } catch (e) {
      return false;
    }
  }

  /// Ensure initial achievements exist for the current user (idempotent)
  /// This method can be called multiple times safely - only creates if initial achievements don't exist
  static Future<void> ensureInitialAchievements() async {
    try {
      print('$_serviceName: 🔍 ensureInitialAchievements called');
      
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: ❌ No current user ID for ensuring achievements');
        return;
      }

      print('$_serviceName: 🔎 Checking if initial achievements already exist for user: $userId');
      
      // IDEMPOTENT CHECK: Check for specific initial achievements, not just any achievements
      final welcomeAchievementDoc = await _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc('welcome_achievement')
          .get();
          
      final profileSetupDoc = await _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc('profile_setup')
          .get();

      if (welcomeAchievementDoc.exists && profileSetupDoc.exists) {
        print('$_serviceName: ✅ Initial achievements already exist, skipping creation');
        return;
      }

      print('$_serviceName: 📝 Initial achievements missing, creating them');
      
      // Create initial achievements (this will create both welcome and profile achievements)
      await _createInitialAchievements(userId);
      
      print('$_serviceName: ✅ Initial achievements ensured successfully');
      
    } catch (e) {
      print('$_serviceName: ❌ Error ensuring initial achievements: $e');
      print('$_serviceName: ❌ Error type: ${e.runtimeType}');
      // Don't throw - this is a background operation that shouldn't block the UI
    }
  }

  /// Update profile completion progress based on user data
  static Future<void> updateProfileCompletion() async {
    try {
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: No current user ID for profile completion update');
        return;
      }

      // Get current user profile data
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      
      if (!userDoc.exists) {
        print('$_serviceName: User document does not exist');
        return;
      }

      final userData = userDoc.data() ?? {};
      
      // Calculate profile completion percentage
      int completionScore = 0;
      final requiredFields = ['name', 'email', 'avatar'];
      final optionalFields = ['accountStatus'];
      
      // Check required fields (each worth 30%)
      for (final field in requiredFields) {
        if (userData[field] != null && userData[field].toString().isNotEmpty && userData[field] != 'default') {
          completionScore += 30;
        }
      }
      
      // Check if user has added at least one account (worth 10%)
      try {
        final accountsSnapshot = await FirebaseFirestore.instance
            .collection('accounts')
            .doc(userId)
            .collection('userAccounts')
            .limit(1)
            .get();
        if (accountsSnapshot.docs.isNotEmpty) {
          completionScore += 10;
        }
      } catch (_) {}

      // Cap at 100%
      completionScore = completionScore.clamp(0, 100);
      
      print('$_serviceName: Profile completion calculated: $completionScore%');

      // Update the profile_setup achievement
      final achievementRef = _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc('profile_setup');
      
      final achievementDoc = await achievementRef.get();
      if (achievementDoc.exists) {
        final isCompleted = completionScore >= 100;
        final updateData = {
          'progress': completionScore,
          'isCompleted': isCompleted,
          'updatedAt': DateTime.now().toIso8601String(),
        };
        
        if (isCompleted && !achievementDoc.data()!['isCompleted']) {
          updateData['completedDate'] = DateTime.now().toIso8601String();
          
          // Track the achievement completion activity
          await trackUserActivity(
            type: 'achievement',
            name: 'Profile Complete',
            description: 'Achievement unlocked: Set up your financial profile',
            points: 50,
          );
        }
        
        await achievementRef.update(updateData);
        print('$_serviceName: Profile completion achievement updated: $completionScore% (completed: $isCompleted)');
      }
      
    } catch (e) {
      print('$_serviceName: Error updating profile completion: $e');
    }
  }

  /// Force create welcome gift achievement for testing
  static Future<void> forceCreateWelcomeGift() async {
    try {
      print('$_serviceName: 🎁 Force creating welcome gift achievement');
      
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: ❌ No current user ID for creating welcome gift');
        return;
      }

      // Create welcome achievement directly
      final welcomeAchievement = Achievement(
        id: 'welcome_achievement',
        name: 'Welcome to ProsperPro',
        description: 'Started your financial journey',
        points: 100,
        icon: 'star',
        isCompleted: true,
        completedDate: DateTime.now(),
        category: 'onboarding',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save to Firestore
      await _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc('welcome_achievement')
          .set(welcomeAchievement.toMap());

      print('$_serviceName: ✅ Welcome gift achievement created successfully');
      
    } catch (e) {
      print('$_serviceName: ❌ Error creating welcome gift: $e');
    }
  }

  /// Public method to ensure welcome gift is created for premium users
  static Future<bool> ensureWelcomeGiftForPremiumUser() async {
    try {
      print('$_serviceName: 🎁 ensureWelcomeGiftForPremiumUser called');
      
      final userId = await _currentUserId;
      if (userId == null) {
        print('$_serviceName: ❌ No current user ID for welcome gift');
        return false;
      }

      // Check if welcome achievement already exists
      final welcomeDoc = await _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc('welcome_achievement')
          .get();

      if (welcomeDoc.exists) {
        print('$_serviceName: ✅ Welcome achievement already exists');
        return true;
      }

      // Create welcome achievement
      final welcomeAchievement = Achievement(
        id: 'welcome_achievement',
        name: 'Welcome to ProsperPro',
        description: 'Started your financial journey',
        points: 100,
        icon: 'star',
        isCompleted: true,
        completedDate: DateTime.now(),
        progress: 100,
        category: 'welcome',
        createdAt: DateTime.now(),
      );

      await _usersCollection
          .doc(userId)
          .collection('achievements')
          .doc('welcome_achievement')
          .set(welcomeAchievement.toMap());

      print('$_serviceName: ✅ Welcome achievement created successfully');
      return true;
    } catch (e) {
      print('$_serviceName: ❌ Error creating welcome gift: $e');
      return false;
    }
  }

  /// Get service information
  static String get serviceInfo => '$_serviceName - Provides real user rewards data from Firestore (Phase 4 implementation)';
}
