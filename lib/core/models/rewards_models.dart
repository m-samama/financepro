import 'package:flutter/material.dart';

/// Represents a financial achievement that users can unlock
class Achievement {
  final String id;
  final String name;
  final String description;
  final int points;
  final String icon;
  final bool isCompleted;
  final DateTime? completedDate;
  final int? progress; // 0-100 percentage
  final String category;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Achievement({
    required this.id,
    required this.name,
    required this.description,
    required this.points,
    required this.icon,
    required this.isCompleted,
    this.completedDate,
    this.progress,
    required this.category,
    required this.createdAt,
    this.updatedAt,
  });

  /// Create Achievement from Firestore data
  factory Achievement.fromMap(Map<String, dynamic> map, String id) {
    return Achievement(
      id: id,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      points: map['points']?.toInt() ?? 0,
      icon: map['icon'] ?? '',
      isCompleted: map['isCompleted'] ?? false,
      completedDate: map['completedDate'] != null 
          ? DateTime.parse(map['completedDate']) 
          : null,
      progress: map['progress']?.toInt(),
      category: map['category'] ?? '',
      createdAt: map['createdAt'] != null 
          ? DateTime.parse(map['createdAt']) 
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null 
          ? DateTime.parse(map['updatedAt']) 
          : null,
    );
  }

  /// Convert Achievement to Firestore data
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'points': points,
      'icon': icon,
      'isCompleted': isCompleted,
      'completedDate': completedDate?.toIso8601String(),
      'progress': progress,
      'category': category,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Create a copy with updated values
  Achievement copyWith({
    String? id,
    String? name,
    String? description,
    int? points,
    String? icon,
    bool? isCompleted,
    DateTime? completedDate,
    int? progress,
    String? category,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Achievement(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      points: points ?? this.points,
      icon: icon ?? this.icon,
      isCompleted: isCompleted ?? this.isCompleted,
      completedDate: completedDate ?? this.completedDate,
      progress: progress ?? this.progress,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  @override
  String toString() {
    return 'Achievement(id: $id, name: $name, isCompleted: $isCompleted, progress: $progress)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Achievement && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Represents a reward that users can redeem
class Reward {
  final String id;
  final String name;
  final String partner;
  final int points;
  final String description;
  final String icon;
  final bool isAvailable;
  final bool requiresPremium;
  final String? qrCode;
  final String? url;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Reward({
    required this.id,
    required this.name,
    required this.partner,
    required this.points,
    required this.description,
    required this.icon,
    required this.isAvailable,
    required this.requiresPremium,
    this.qrCode,
    this.url,
    required this.createdAt,
    this.updatedAt,
  });

  /// Create Reward from Firestore data
  factory Reward.fromMap(Map<String, dynamic> map, String id) {
    return Reward(
      id: id,
      name: map['name'] ?? '',
      partner: map['partner'] ?? '',
      points: map['points']?.toInt() ?? 0,
      description: map['description'] ?? '',
      icon: map['icon'] ?? '',
      isAvailable: map['isAvailable'] ?? true,
      requiresPremium: map['requiresPremium'] ?? false,
      qrCode: map['qrCode'],
      url: map['url'],
      createdAt: map['createdAt'] != null 
          ? DateTime.parse(map['createdAt']) 
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null 
          ? DateTime.parse(map['updatedAt']) 
          : null,
    );
  }

  /// Convert Reward to Firestore data
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'partner': partner,
      'points': points,
      'description': description,
      'icon': icon,
      'isAvailable': isAvailable,
      'requiresPremium': requiresPremium,
      'qrCode': qrCode,
      'url': url,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Create a copy with updated values
  Reward copyWith({
    String? id,
    String? name,
    String? partner,
    int? points,
    String? description,
    String? icon,
    bool? isAvailable,
    bool? requiresPremium,
    String? qrCode,
    String? url,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Reward(
      id: id ?? this.id,
      name: name ?? this.name,
      partner: partner ?? this.partner,
      points: points ?? this.points,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      isAvailable: isAvailable ?? this.isAvailable,
      requiresPremium: requiresPremium ?? this.requiresPremium,
      qrCode: qrCode ?? this.qrCode,
      url: url ?? this.url,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  @override
  String toString() {
    return 'Reward(id: $id, name: $name, partner: $partner, points: $points)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Reward && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Represents an activity or milestone in the user's financial journey
class Activity {
  final String id;
  final String name;
  final String partner;
  final int points;
  final String description;
  final String icon;
  final bool isAvailable;
  final bool requiresPremium;
  final String? url;
  final String type; // achievement, milestone, bonus, integration
  final String action;
  final DateTime date;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Activity({
    required this.id,
    required this.name,
    required this.partner,
    required this.points,
    required this.description,
    required this.icon,
    required this.isAvailable,
    required this.requiresPremium,
    this.url,
    required this.type,
    required this.action,
    required this.date,
    required this.createdAt,
    this.updatedAt,
  });

  /// Create Activity from Firestore data
  factory Activity.fromMap(Map<String, dynamic> map, String id) {
    return Activity(
      id: id,
      name: map['name'] ?? '',
      partner: map['partner'] ?? '',
      points: map['points']?.toInt() ?? 0,
      description: map['description'] ?? '',
      icon: map['icon'] ?? '',
      isAvailable: map['isAvailable'] ?? true,
      requiresPremium: map['requiresPremium'] ?? false,
      url: map['url'],
      type: map['type'] ?? 'bonus',
      action: map['action'] ?? '',
      date: map['date'] != null 
          ? DateTime.parse(map['date']) 
          : DateTime.now(),
      createdAt: map['createdAt'] != null 
          ? DateTime.parse(map['createdAt']) 
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null 
          ? DateTime.parse(map['updatedAt']) 
          : null,
    );
  }

  /// Convert Activity to Firestore data
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'partner': partner,
      'points': points,
      'description': description,
      'icon': icon,
      'isAvailable': isAvailable,
      'requiresPremium': requiresPremium,
      'url': url,
      'type': type,
      'action': action,
      'date': date.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Create a copy with updated values
  Activity copyWith({
    String? id,
    String? name,
    String? partner,
    int? points,
    String? description,
    String? icon,
    bool? isAvailable,
    bool? requiresPremium,
    String? url,
    String? type,
    String? action,
    DateTime? date,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Activity(
      id: id ?? this.id,
      name: name ?? this.name,
      partner: partner ?? this.partner,
      points: points ?? this.points,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      isAvailable: isAvailable ?? this.isAvailable,
      requiresPremium: requiresPremium ?? this.requiresPremium,
      url: url ?? this.url,
      type: type ?? this.type,
      action: action ?? this.action,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  @override
  String toString() {
    return 'Activity(id: $id, name: $name, type: $type, date: $date)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Activity && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Represents the complete rewards data structure
class RewardsData {
  final int totalPoints;
  final bool premiumStatus;
  final List<Achievement> achievements;
  final List<Reward> availableRewards;
  final List<Activity> recentActivities;
  final DateTime lastUpdated;

  const RewardsData({
    required this.totalPoints,
    required this.premiumStatus,
    required this.achievements,
    required this.availableRewards,
    required this.recentActivities,
    required this.lastUpdated,
  });

  /// Create RewardsData from Firestore data
  factory RewardsData.fromMap(Map<String, dynamic> map) {
    return RewardsData(
      totalPoints: map['totalPoints']?.toInt() ?? 0,
      premiumStatus: map['premiumStatus'] ?? false,
      achievements: (map['achievements'] as List<dynamic>?)
          ?.map((e) => Achievement.fromMap(e as Map<String, dynamic>, e['id'] ?? ''))
          .toList() ?? [],
      availableRewards: (map['availableRewards'] as List<dynamic>?)
          ?.map((e) => Reward.fromMap(e as Map<String, dynamic>, e['id'] ?? ''))
          .toList() ?? [],
      recentActivities: (map['recentActivities'] as List<dynamic>?)
          ?.map((e) => Activity.fromMap(e as Map<String, dynamic>, e['id'] ?? ''))
          .toList() ?? [],
      lastUpdated: map['lastUpdated'] != null 
          ? DateTime.parse(map['lastUpdated']) 
          : DateTime.now(),
    );
  }

  /// Convert RewardsData to Firestore data
  Map<String, dynamic> toMap() {
    return {
      'totalPoints': totalPoints,
      'premiumStatus': premiumStatus,
      'achievements': achievements.map((e) => e.toMap()).toList(),
      'availableRewards': availableRewards.map((e) => e.toMap()).toList(),
      'recentActivities': recentActivities.map((e) => e.toMap()).toList(),
      'lastUpdated': lastUpdated.toIso8601String(),
    };
  }

  /// Create a copy with updated values
  RewardsData copyWith({
    int? totalPoints,
    bool? premiumStatus,
    List<Achievement>? achievements,
    List<Reward>? availableRewards,
    List<Activity>? recentActivities,
    DateTime? lastUpdated,
  }) {
    return RewardsData(
      totalPoints: totalPoints ?? this.totalPoints,
      premiumStatus: premiumStatus ?? this.premiumStatus,
      achievements: achievements ?? this.achievements,
      availableRewards: availableRewards ?? this.availableRewards,
      recentActivities: recentActivities ?? this.recentActivities,
      lastUpdated: lastUpdated ?? DateTime.now(),
    );
  }

  @override
  String toString() {
    return 'RewardsData(totalPoints: $totalPoints, achievements: ${achievements.length}, rewards: ${availableRewards.length}, activities: ${recentActivities.length})';
  }
}
