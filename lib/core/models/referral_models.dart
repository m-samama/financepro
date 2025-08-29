import 'package:cloud_firestore/cloud_firestore.dart';

enum ReferralStatus {
  pending,    // Link shared but no signup yet
  completed,  // User successfully signed up
  expired,    // Link expired or invalid
}

enum ReferralRewardStatus {
  pending,    // Working towards reward
  earned,     // Reward earned but not claimed
  claimed,    // Reward has been claimed
}

class ReferralCode {
  final String code;
  final String userId;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isActive;
  final Map<String, dynamic>? utmParameters;

  ReferralCode({
    required this.code,
    required this.userId,
    required this.createdAt,
    this.expiresAt,
    this.isActive = true,
    this.utmParameters,
  });

  factory ReferralCode.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReferralCode(
      code: doc.id,
      userId: data['userId'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      isActive: data['isActive'] ?? true,
      utmParameters: data['utmParameters'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'isActive': isActive,
      'utmParameters': utmParameters,
    };
  }
}

class ReferralActivity {
  final String id;
  final String referredUserId;
  final String referredUserEmail;
  final DateTime signupDate;
  final ReferralStatus status;
  final String? userDisplayName;

  ReferralActivity({
    required this.id,
    required this.referredUserId,
    required this.referredUserEmail,
    required this.signupDate,
    required this.status,
    this.userDisplayName,
  });

  factory ReferralActivity.fromFirestore(Map<String, dynamic> data, String id) {
    return ReferralActivity(
      id: id,
      referredUserId: data['referredUserId'] ?? '',
      referredUserEmail: data['referredUserEmail'] ?? '',
      signupDate: (data['signupDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: _parseStatus(data['status']),
      userDisplayName: data['userDisplayName'],
    );
  }

  static ReferralStatus _parseStatus(String? status) {
    switch (status) {
      case 'completed':
        return ReferralStatus.completed;
      case 'expired':
        return ReferralStatus.expired;
      default:
        return ReferralStatus.pending;
    }
  }

  Map<String, dynamic> toFirestore() {
    return {
      'referredUserId': referredUserId,
      'referredUserEmail': referredUserEmail,
      'signupDate': Timestamp.fromDate(signupDate),
      'status': status.name,
      'userDisplayName': userDisplayName,
    };
  }
}

class ReferralProgress {
  final String userId;
  final List<ReferralActivity> referrals;
  final int totalSuccessfulReferrals;
  final int targetReferrals;
  final ReferralRewardStatus rewardStatus;
  final DateTime? lastUpdated;
  final DateTime? rewardEarnedAt;
  final DateTime? rewardClaimedAt;

  ReferralProgress({
    required this.userId,
    this.referrals = const [],
    this.totalSuccessfulReferrals = 0,
    this.targetReferrals = 3,
    this.rewardStatus = ReferralRewardStatus.pending,
    this.lastUpdated,
    this.rewardEarnedAt,
    this.rewardClaimedAt,
  });

  factory ReferralProgress.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final referralsList = data['referrals'] as List<dynamic>? ?? [];
    
    return ReferralProgress(
      userId: doc.id,
      referrals: referralsList
          .map((r) => ReferralActivity.fromFirestore(
              r as Map<String, dynamic>, r['id'] ?? ''))
          .toList(),
      totalSuccessfulReferrals: data['totalSuccessfulReferrals'] ?? 0,
      targetReferrals: data['targetReferrals'] ?? 3,
      rewardStatus: _parseRewardStatus(data['rewardStatus']),
      lastUpdated: (data['lastUpdated'] as Timestamp?)?.toDate(),
      rewardEarnedAt: (data['rewardEarnedAt'] as Timestamp?)?.toDate(),
      rewardClaimedAt: (data['rewardClaimedAt'] as Timestamp?)?.toDate(),
    );
  }

  static ReferralRewardStatus _parseRewardStatus(String? status) {
    switch (status) {
      case 'earned':
        return ReferralRewardStatus.earned;
      case 'claimed':
        return ReferralRewardStatus.claimed;
      default:
        return ReferralRewardStatus.pending;
    }
  }

  Map<String, dynamic> toFirestore() {
    return {
      'referrals': referrals.map((r) => r.toFirestore()).toList(),
      'totalSuccessfulReferrals': totalSuccessfulReferrals,
      'targetReferrals': targetReferrals,
      'rewardStatus': rewardStatus.name,
      'lastUpdated': Timestamp.fromDate(DateTime.now()),
      'rewardEarnedAt': rewardEarnedAt != null 
          ? Timestamp.fromDate(rewardEarnedAt!) 
          : null,
      'rewardClaimedAt': rewardClaimedAt != null 
          ? Timestamp.fromDate(rewardClaimedAt!) 
          : null,
    };
  }

  // Helper methods
  double get progressPercentage {
    return (totalSuccessfulReferrals / targetReferrals).clamp(0.0, 1.0);
  }

  int get remainingReferrals {
    return (targetReferrals - totalSuccessfulReferrals).clamp(0, targetReferrals);
  }

  bool get hasEarnedReward {
    return totalSuccessfulReferrals >= targetReferrals;
  }

  bool get canClaimReward {
    return hasEarnedReward && rewardStatus == ReferralRewardStatus.earned;
  }

  List<ReferralActivity> get successfulReferrals {
    return referrals.where((r) => r.status == ReferralStatus.completed).toList();
  }

  List<ReferralActivity> get pendingReferrals {
    return referrals.where((r) => r.status == ReferralStatus.pending).toList();
  }
}

class ReferralStats {
  final int totalShares;
  final int totalSignups;
  final int totalRewardsEarned;
  final double conversionRate;
  final DateTime? lastActivityDate;

  ReferralStats({
    this.totalShares = 0,
    this.totalSignups = 0,
    this.totalRewardsEarned = 0,
    this.conversionRate = 0.0,
    this.lastActivityDate,
  });

  factory ReferralStats.fromProgress(ReferralProgress progress) {
    final successfulReferrals = progress.successfulReferrals.length;
    final totalReferrals = progress.referrals.length;
    final conversionRate = totalReferrals > 0 
        ? (successfulReferrals / totalReferrals) 
        : 0.0;

    return ReferralStats(
      totalShares: totalReferrals,
      totalSignups: successfulReferrals,
      totalRewardsEarned: progress.rewardStatus == ReferralRewardStatus.claimed ? 1 : 0,
      conversionRate: conversionRate,
      lastActivityDate: progress.lastUpdated,
    );
  }
}
