import '../models/rewards_models.dart';

/// Service that provides mock rewards data for non-premium users
class MockRewardsService {
  static const String _serviceName = 'MockRewardsService';

  /// Get mock achievements data
  static List<Achievement> getMockAchievements() {
    return [
      Achievement(
        id: 'mock_achievement_1',
        name: 'Credit Card Conqueror',
        description: 'Paid off a credit card completely',
        points: 500,
        icon: 'credit_card',
        isCompleted: true,
        completedDate: DateTime(2024, 1, 15),
        category: 'debt_payment',
        createdAt: DateTime(2024, 1, 1),
        updatedAt: DateTime(2024, 1, 15),
      ),
      Achievement(
        id: 'mock_achievement_2',
        name: 'Bill Master',
        description: 'Paid all bills on time for 3 consecutive months',
        points: 300,
        icon: 'schedule',
        isCompleted: true,
        completedDate: DateTime(2024, 1, 10),
        category: 'timely_payment',
        createdAt: DateTime(2024, 1, 1),
        updatedAt: DateTime(2024, 1, 10),
      ),
      Achievement(
        id: 'mock_achievement_3',
        name: 'Debt Avalanche Champion',
        description: 'Successfully completed Debt Avalanche strategy',
        points: 1000,
        icon: 'trending_down',
        isCompleted: false,
        progress: 75,
        category: 'strategy',
        createdAt: DateTime(2024, 1, 1),
      ),
      Achievement(
        id: 'mock_achievement_4',
        name: 'Snowball Success',
        description: 'Completed Debt Snowball strategy',
        points: 1000,
        icon: 'snowboarding',
        isCompleted: false,
        progress: 45,
        category: 'strategy',
        createdAt: DateTime(2024, 1, 1),
      ),
      Achievement(
        id: 'mock_achievement_5',
        name: 'Emergency Fund Hero',
        description: 'Built 6-month emergency fund',
        points: 750,
        icon: 'savings',
        isCompleted: false,
        progress: 60,
        category: 'savings',
        createdAt: DateTime(2024, 1, 1),
      ),
      Achievement(
        id: 'mock_achievement_6',
        name: 'Budget Master',
        description: 'Stayed within budget for 6 consecutive months',
        points: 400,
        icon: 'account_balance_wallet',
        isCompleted: false,
        progress: 33,
        category: 'budgeting',
        createdAt: DateTime(2024, 1, 1),
      ),
    ];
  }

  /// Get mock rewards data
  static List<Reward> getMockRewards() {
    return [
      Reward(
        id: 'mock_reward_1',
        name: 'Free Coffee',
        partner: 'Starbucks',
        points: 100,
        description: 'Redeem for a free coffee of your choice',
        icon: 'local_cafe',
        isAvailable: true,
        requiresPremium: false,
        qrCode: 'premium_only',
        createdAt: DateTime(2024, 1, 1),
      ),
      Reward(
        id: 'mock_reward_2',
        name: '50% Off Lunch',
        partner: 'Local Cafe',
        points: 250,
        description: 'Get 50% off your lunch order',
        icon: 'restaurant',
        isAvailable: true,
        requiresPremium: true,
        qrCode: 'premium_only',
        createdAt: DateTime(2024, 1, 1),
      ),
      Reward(
        id: 'mock_reward_3',
        name: 'Free Movie Ticket',
        partner: 'AMC Theaters',
        points: 500,
        description: 'Enjoy a free movie of your choice',
        icon: 'movie',
        isAvailable: true,
        requiresPremium: true,
        qrCode: 'premium_only',
        createdAt: DateTime(2024, 1, 1),
      ),
      Reward(
        id: 'mock_reward_4',
        name: 'Amazon Gift Card',
        partner: 'Amazon',
        points: 1000,
        description: '\$10 Amazon gift card',
        icon: 'card_giftcard',
        isAvailable: true,
        requiresPremium: false,
        qrCode: 'premium_only',
        createdAt: DateTime(2024, 1, 1),
      ),
    ];
  }

  /// Get mock activities data
  static List<Activity> getMockActivities() {
    return [
      Activity(
        id: 'mock_activity_1',
        name: 'Financial Literacy Resources',
        partner: 'U.S. Department of Education',
        points: 0,
        description: 'Free comprehensive guide to financial literacy education resources, curricula, and programs for all ages',
        icon: 'school',
        isAvailable: true,
        requiresPremium: false,
        url: 'https://www.ed.gov/sites/ed/files/2023/03/Y4Y_Financial-Literacy-Resources.pdf',
        type: 'bonus',
        action: 'Free Resource Unlocked',
        date: DateTime.now(),
        createdAt: DateTime(2024, 1, 1),
      ),
    ];
  }

  /// Get complete mock rewards data
  static RewardsData getMockRewardsData() {
    return RewardsData(
      totalPoints: 2840,
      premiumStatus: false,
      achievements: getMockAchievements(),
      availableRewards: getMockRewards(),
      recentActivities: getMockActivities(),
      lastUpdated: DateTime.now(),
    );
  }

  /// Get mock data as a Map (for backward compatibility)
  static Map<String, dynamic> getMockDataMap() {
    final mockData = getMockRewardsData();
    return {
      "totalPoints": mockData.totalPoints,
      "premiumStatus": mockData.premiumStatus,
      "achievements": mockData.achievements.map((a) => a.toMap()).toList(),
      "availableRewards": mockData.availableRewards.map((r) => r.toMap()).toList(),
      "recentActivities": mockData.recentActivities.map((a) => a.toMap()).toList(),
    };
  }

  /// Calculate total points from mock achievements
  static int calculateMockTotalPoints() {
    final achievements = getMockAchievements();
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
  }

  /// Get mock achievement by ID
  static Achievement? getMockAchievementById(String id) {
    try {
      return getMockAchievements().firstWhere((achievement) => achievement.id == id);
    } catch (e) {
      print('$_serviceName: Achievement with ID $id not found');
      return null;
    }
  }

  /// Get mock reward by ID
  static Reward? getMockRewardById(String id) {
    try {
      return getMockRewards().firstWhere((reward) => reward.id == id);
    } catch (e) { 
      print('$_serviceName: Reward with ID $id not found');
      return null;
    }
  }

  /// Get mock activity by ID
  static Activity? getMockActivityById(String id) {
    try {
      return getMockActivities().firstWhere((activity) => activity.id == id);
    } catch (e) {
      print('$_serviceName: Activity with ID $id not found');
      return null;
    }
  }

  /// Check if mock data is available
  static bool get isMockDataAvailable => true;

  /// Get service information
  static String get serviceInfo => '$_serviceName - Provides mock rewards data for demonstration purposes';
}
