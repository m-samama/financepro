import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_export.dart';
import '../../widgets/custom_icon_widget.dart';
import '../common/premium_upgrade_dialog.dart';

class Rewards extends StatefulWidget {
  const Rewards({super.key});

  @override
  State<Rewards> createState() => _RewardsState();
}

class _RewardsState extends State<Rewards> with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;
  bool _isPremiumMember = false; // Driven by EntitlementsService

  // Mock financial achievements and rewards data
  final Map<String, dynamic> _rewardsData = {
    "totalPoints": 2840,
    "premiumStatus": false,
    "achievements": [
      {
        "name": "Credit Card Conqueror",
        "description": "Paid off a credit card completely",
        "points": 500,
        "icon": "credit_card",
        "isCompleted": true,
        "completedDate": "2024-01-15",
        "category": "debt_payment",
      },
      {
        "name": "Bill Master",
        "description": "Paid all bills on time for 3 consecutive months",
        "points": 300,
        "icon": "schedule",
        "isCompleted": true,
        "completedDate": "2024-01-10",
        "category": "timely_payment",
      },
      {
        "name": "Debt Avalanche Champion",
        "description": "Successfully completed Debt Avalanche strategy",
        "points": 1000,
        "icon": "trending_down",
        "isCompleted": false,
        "progress": 75, // 75% complete
        "category": "strategy",
      },
      {
        "name": "Snowball Success",
        "description": "Completed Debt Snowball strategy",
        "points": 1000,
        "icon": "snowboarding",
        "isCompleted": false,
        "progress": 45, // 45% complete
        "category": "strategy",
      },
      {
        "name": "Emergency Fund Hero",
        "description": "Built 6-month emergency fund",
        "points": 750,
        "icon": "savings",
        "isCompleted": false,
        "progress": 60, // 60% complete
        "category": "savings",
      },
      {
        "name": "Budget Master",
        "description": "Stayed within budget for 6 consecutive months",
        "points": 400,
        "icon": "account_balance_wallet",
        "isCompleted": false,
        "progress": 33, // 33% complete
        "category": "budgeting",
      },
    ],
    "availableRewards": [
      {
        "name": "Free Coffee",
        "partner": "Starbucks",
        "points": 100,
        "description": "Redeem for a free coffee of your choice",
        "icon": "local_cafe",
        "isAvailable": true,
        "requiresPremium": false,
        "qrCode": "premium_only",
      },
      {
        "name": "50% Off Lunch",
        "partner": "Local Cafe",
        "points": 250,
        "description": "Get 50% off your lunch order",
        "icon": "restaurant",
        "isAvailable": true,
        "requiresPremium": true,
        "qrCode": "premium_only",
      },
      {
        "name": "Free Movie Ticket",
        "partner": "AMC Theaters",
        "points": 500,
        "description": "Enjoy a free movie of your choice",
        "icon": "movie",
        "isAvailable": true,
        "requiresPremium": true,
        "qrCode": "premium_only",
      },
      {
        "name": "Amazon Gift Card",
        "partner": "Amazon",
        "points": 1000,
        "description": "\$10 Amazon gift card",
        "icon": "card_giftcard",
        "isAvailable": true,
        "requiresPremium": false,
        "qrCode": "premium_only",
      },
    ],
    "recentActivities": [
      {
        "name": "Financial Literacy Resources",
        "partner": "U.S. Department of Education",
        "points": 0,
        "description": "Free comprehensive guide to financial literacy education resources, curricula, and programs for all ages",
        "icon": "school",
        "isAvailable": true,
        "requiresPremium": false,
        "url": "https://www.ed.gov/sites/ed/files/2023/03/Y4Y_Financial-Literacy-Resources.pdf",
        "type": "bonus",
        "action": "Free Resource Unlocked",
        "date": "Today",
      },
    ],
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: 0);
    _isPremiumMember = EntitlementsService.instance.isPremium.value;
    EntitlementsService.instance.isPremium.addListener(_onEntitlementChanged);
  }

  @override
  void dispose() {
    EntitlementsService.instance.isPremium.removeListener(_onEntitlementChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onEntitlementChanged() {
    if (!mounted) return;
    setState(() {
      _isPremiumMember = EntitlementsService.instance.isPremium.value;
    });
  }

  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(seconds: 2));

    setState(() {
      _isLoading = false;
    });
  }

  void _showPremiumUpgradeDialog() {
    showPremiumUpgradeDialog(context);
  }

  Future<void> _launchURL(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open link'),
            backgroundColor: AppTheme.getErrorColor(),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening link: $e'),
          backgroundColor: AppTheme.getErrorColor(),
        ),
      );
    }
  }

  Widget _buildPremiumFeature(String title, String description) {
    return Padding(
      padding: EdgeInsets.only(bottom: 1.h),
      child: Row(
        children: [
          Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 20,
          ),
          SizedBox(width: 2.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  description,
                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Financial Rewards',
          style: AppTheme.lightTheme.appBarTheme.titleTextStyle,
        ),
        backgroundColor: const Color(0xFF70A1C0),
        foregroundColor: AppTheme.lightTheme.appBarTheme.foregroundColor,
        elevation: AppTheme.lightTheme.appBarTheme.elevation,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: CustomIconWidget(
            iconName: 'arrow_back',
            color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
            size: 24,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _refreshData,
            icon: CustomIconWidget(
              iconName: 'refresh',
              color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
              size: 24,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.lightTheme.colorScheme.onPrimary,
          labelColor: AppTheme.lightTheme.colorScheme.onPrimary,
          unselectedLabelColor:
              AppTheme.lightTheme.colorScheme.onPrimary.withValues(alpha: 0.7),
          labelStyle: AppTheme.lightTheme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: AppTheme.lightTheme.textTheme.labelMedium,
          tabs: [
            const Tab(text: 'Achievements'),
            const Tab(text: 'Rewards'),
            const Tab(text: 'Activity'),
          ],
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshData,
          color: AppTheme.lightTheme.primaryColor,
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.lightTheme.primaryColor,
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildGatedWrapper(child: _buildAchievementsTab()),
                    _buildGatedWrapper(child: _buildRewardsTab()),
                    _buildActivityTab(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildGatedWrapper({required Widget child}) {
    if (_isPremiumMember) return child;
    return Stack(
      children: [
        IgnorePointer(child: child, ignoring: true),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock, color: Colors.white, size: 36),
                  SizedBox(height: 8),
                  Text(
                    'Premium Required',
                    style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 6),
                  ElevatedButton(
                    onPressed: _showPremiumUpgradeDialog,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Unlock Premium'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAchievementsTab() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Points Summary Card
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(4.w),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF70A1C0),
                  const Color(0xFF70A1C0).withValues(alpha: 0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Points',
                      style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!_isPremiumMember)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star,
                              color: Colors.amber,
                              size: 16,
                            ),
                            SizedBox(width: 1.w),
                            Text(
                              'Free',
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: Colors.amber,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 1.h),
                Text(
                  '${_rewardsData["totalPoints"]}',
                  style: AppTheme.lightTheme.textTheme.displayMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 1.h),
                if (_isPremiumMember)
                  Text(
                    'Premium Member - Unlock all rewards!',
                    style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                      color: Colors.amber,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    'Upgrade to Premium to unlock QR code rewards',
                    style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 3.h),

          // Achievements List
          Text(
            'Financial Achievements',
            style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 2.h),
          
          ..._rewardsData["achievements"].map<Widget>((achievement) {
            final isCompleted = achievement["isCompleted"] as bool;
            final hasProgress = achievement.containsKey("progress");
            
            return Container(
              margin: EdgeInsets.only(bottom: 2.h),
              padding: EdgeInsets.all(3.w),
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCompleted 
                      ? AppTheme.getSuccessColor().withValues(alpha: 0.3)
                      : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: isCompleted 
                              ? AppTheme.getSuccessColor().withValues(alpha: 0.1)
                              : AppTheme.lightTheme.primaryColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomIconWidget(
                          iconName: achievement["icon"],
                          color: isCompleted 
                              ? AppTheme.getSuccessColor()
                              : AppTheme.lightTheme.primaryColor,
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              achievement["name"],
                              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              achievement["description"],
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                        decoration: BoxDecoration(
                          color: isCompleted 
                              ? AppTheme.getSuccessColor().withValues(alpha: 0.1)
                              : AppTheme.lightTheme.primaryColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${achievement["points"]} pts',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: isCompleted 
                                ? AppTheme.getSuccessColor()
                                : AppTheme.lightTheme.primaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (hasProgress && !isCompleted) ...[
                    SizedBox(height: 2.h),
                    LinearProgressIndicator(
                      value: (achievement["progress"] as int) / 100,
                      backgroundColor: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.lightTheme.primaryColor,
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      '${achievement["progress"]}% Complete',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (isCompleted) ...[
                    SizedBox(height: 1.h),
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: AppTheme.getSuccessColor(),
                          size: 16,
                        ),
                        SizedBox(width: 1.w),
                        Text(
                          'Completed on ${achievement["completedDate"]}',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.getSuccessColor(),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildRewardsTab() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Premium Upgrade Banner
          if (!_isPremiumMember)
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(4.w),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.amber,
                    Colors.orange,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.star,
                        color: Colors.white,
                        size: 24,
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                          'Upgrade to Premium',
                          style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 1.h),
                  Text(
                    'Unlock QR code rewards and instant redemptions at partner locations!',
                    style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  SizedBox(height: 2.h),
                  ElevatedButton(
                    onPressed: _showPremiumUpgradeDialog,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.amber,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Learn More'),
                  ),
                ],
              ),
            ),
          
          if (!_isPremiumMember) SizedBox(height: 3.h),

          Text(
            'Available Rewards',
            style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 2.h),
          
          // Available Rewards
          ..._rewardsData["availableRewards"].map<Widget>((reward) {
            final requiresPremium = reward["requiresPremium"] as bool;
            final canRedeem = _isPremiumMember || !requiresPremium;
            
            return Container(
              margin: EdgeInsets.only(bottom: 2.h),
              padding: EdgeInsets.all(3.w),
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: requiresPremium && !_isPremiumMember
                      ? Colors.amber.withValues(alpha: 0.3)
                      : AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: AppTheme.lightTheme.primaryColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomIconWidget(
                          iconName: reward["icon"],
                          color: AppTheme.lightTheme.primaryColor,
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  reward["name"],
                                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (requiresPremium && !_isPremiumMember) ...[
                                  SizedBox(width: 1.w),
                                  Icon(
                                    Icons.star,
                                    color: Colors.amber,
                                    size: 16,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              reward["partner"],
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              reward["description"],
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                            decoration: BoxDecoration(
                              color: AppTheme.lightTheme.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${reward["points"]} pts',
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(height: 1.h),
                          ElevatedButton(
                            onPressed: canRedeem ? () {
                              if (requiresPremium && !_isPremiumMember) {
                                _showPremiumUpgradeDialog();
                              } else {
                                // TODO: Implement redemption logic
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Redeeming ${reward["name"]}...'),
                                    backgroundColor: AppTheme.lightTheme.primaryColor,
                                  ),
                                );
                              }
                            } : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: canRedeem 
                                  ? AppTheme.lightTheme.primaryColor
                                  : Colors.grey,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              requiresPremium && !_isPremiumMember ? 'Premium' : 'Redeem',
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildActivityTab() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Activity',
            style: AppTheme.lightTheme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            'Your First Gift Has Been Unlocked ⤵️',
            style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.lightTheme.primaryColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 2.h),
          
          // Recent Activities
          ..._rewardsData["recentActivities"].map<Widget>((activity) {
            return Container(
              margin: EdgeInsets.only(bottom: 2.h),
              padding: EdgeInsets.all(3.w),
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.3),
                ),
              ),
              child: InkWell(
                onTap: () {
                  if (activity.containsKey("url")) {
                    _launchURL(activity["url"]);
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: EdgeInsets.all(3.w),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: _getActivityColor(activity["type"]).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomIconWidget(
                          iconName: activity["icon"],
                          color: _getActivityColor(activity["type"]),
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activity["name"],
                              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              activity["partner"],
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              activity["description"],
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            SizedBox(height: 1.h),
                            Row(
                              children: [
                                Icon(
                                  Icons.link,
                                  color: AppTheme.lightTheme.primaryColor,
                                  size: 16,
                                ),
                                SizedBox(width: 1.w),
                                Text(
                                  'Tap to open resource',
                                  style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                    color: AppTheme.lightTheme.primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
                        decoration: BoxDecoration(
                          color: _getActivityColor(activity["type"]).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Free',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: _getActivityColor(activity["type"]),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Color _getActivityColor(String type) {
    switch (type) {
      case 'achievement':
        return AppTheme.getSuccessColor();
      case 'milestone':
        return AppTheme.lightTheme.primaryColor;
      case 'bonus':
        return Colors.amber;
      case 'integration':
        return Colors.blue;
      default:
        return AppTheme.lightTheme.primaryColor;
    }
  }

  String _getActivityIcon(String type) {
    switch (type) {
      case 'achievement':
        return 'emoji_events';
      case 'milestone':
        return 'flag';
      case 'bonus':
        return 'star';
      case 'integration':
        return 'link';
      default:
        return 'trending_up';
    }
  }
}
