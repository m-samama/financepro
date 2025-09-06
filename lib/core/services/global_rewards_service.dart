import '../models/rewards_models.dart';

/// Provides global (non user-specific) activities that should appear for all users.
class GlobalRewardsService {
  GlobalRewardsService._();

  static List<Activity> getDefaultGlobalActivities() {
    return [
      Activity(
        id: 'global_ed_finlit_pdf',
        name: 'Financial Literacy Resources',
        partner: 'U.S. Department of Education',
        points: 0,
        description:
            'Free comprehensive guide to financial literacy education resources, curricula, and programs for all ages',
        icon: 'school',
        isAvailable: true,
        requiresPremium: false,
        url:
            'https://www.ed.gov/sites/ed/files/2023/03/Y4Y_Financial-Literacy-Resources.pdf',
        type: 'bonus',
        action: 'Free Resource Unlocked',
        date: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    ];
  }
}


