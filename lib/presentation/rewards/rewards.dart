import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_export.dart';
import '../common/premium_overlay.dart';
import '../../services/premium_upgrade_service.dart';

class Rewards extends StatefulWidget {
  const Rewards({super.key});

  @override
  State<Rewards> createState() => _RewardsState();
}

class _RewardsState extends State<Rewards> with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;
  bool _isPremiumMember = false; // Driven by EntitlementsService
  bool _isInitialized = false; // Track initialization state
  bool _isHandlingPurchaseResult = false; // Navigation guard
  bool _showPremiumWelcomeBanner = false; // Show premium welcome notification
  
  // Use the new dynamic data system
  RewardsStateManager? _rewardsStateManager;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: 0);
    
    // Initialize state manager first - create instance immediately
    _rewardsStateManager = RewardsStateManager.instance;
    _rewardsStateManager!.addListener(_onRewardsStateChanged);
    
    _isPremiumMember = EntitlementsService.instance.isPremium.value;
    EntitlementsService.instance.isPremium.addListener(_onEntitlementChanged);
    
    // Then initialize data asynchronously
    _initializeData();
  }

  Future<void> _initializeData() async {
    if (_rewardsStateManager == null) return;
    
    try {
      print('Rewards: Starting initialization...');
      await _rewardsStateManager!.initialize();
      print('Rewards: Initialization complete - hasData: ${_rewardsStateManager!.hasData}, isLoading: ${_rewardsStateManager!.isLoading}');
      
      // Mark as initialized and trigger rebuild
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      print('Error initializing rewards data: $e');
    }
  }

  @override
  void dispose() {
    EntitlementsService.instance.isPremium.removeListener(_onEntitlementChanged);
    if (_rewardsStateManager != null) {
      _rewardsStateManager!.removeListener(_onRewardsStateChanged);
      // Don't dispose singleton - it's shared across the app
    }
    _tabController.dispose();
    super.dispose();
  }

  void _onEntitlementChanged() {
    print('Rewards: _onEntitlementChanged called - mounted: $mounted');
    if (!mounted) return;
    
    final newPremiumStatus = EntitlementsService.instance.isPremium.value;
    print('Rewards: Premium status changed to: $newPremiumStatus (was: $_isPremiumMember)');
    
    // Show welcome banner if user just became premium
    if (!_isPremiumMember && newPremiumStatus) {
      setState(() {
        _showPremiumWelcomeBanner = true;
      });
      // Auto-hide banner after 5 seconds
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) {
          setState(() {
            _showPremiumWelcomeBanner = false;
          });
        }
      });
    }
    
    setState(() {
      _isPremiumMember = newPremiumStatus;
    });
    
    // Refresh rewards data when premium status changes
    if (_rewardsStateManager != null) {
      print('Rewards: 🔄 Premium status changed, triggering data refresh...');
      debugPrint('[Rewards] 📊 Entitlement change detected - refreshing data (NOT navigating)');
      _rewardsStateManager!.refreshData();
      print('Rewards: ✅ Data refresh triggered for premium status change');
    } else {
      print('Rewards: ⚠️ Cannot refresh data - rewards state manager is null');
    }
  }

  void _onRewardsStateChanged() {
    if (!mounted) return;
    if (_rewardsStateManager != null) {
      print('Rewards: State changed - hasData: ${_rewardsStateManager!.hasData}, isLoading: ${_rewardsStateManager!.isLoading}, isInitialized: $_isInitialized');
    }
    setState(() {
      // Trigger rebuild when rewards state changes
    });
  }

  Future<void> _refreshData() async {
    if (_rewardsStateManager == null) return;
    
    setState(() {
      _isLoading = true;
    });

    // Use the new data system to refresh
    await _rewardsStateManager!.refreshData();

    setState(() {
      _isLoading = false;
    });
  }

  void _showPremiumUpgradeDialog() async {
    if (_isHandlingPurchaseResult) {
      debugPrint('[Rewards] ⚠️ Already handling purchase result - ignoring duplicate call');
      return;
    }
    
    debugPrint('[Rewards] 🚀 Initiating premium upgrade flow via service');
    _isHandlingPurchaseResult = true;
    
    try {
      // Use the centralized service for secure upgrade flow
      await PremiumUpgradeService.initiateUpgrade(
        context,
        returnRoute: AppRoutes.rewards,
      );
      
      debugPrint('[Rewards] ✅ Premium upgrade flow completed via service');
      
      // Refresh data and update UI if user is now premium
      if (EntitlementsService.instance.isPremium.value) {
        debugPrint('[Rewards] 💎 User is now premium - refreshing data');
        if (_rewardsStateManager != null) {
          _rewardsStateManager!.refreshData();
        }
        setState(() {
          _isPremiumMember = true;
        });
      }
    } catch (e) {
      debugPrint('[Rewards] 💥 Error in premium upgrade flow: $e');
      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Unable to start upgrade process. Please try again.'),
            backgroundColor: AppTheme.getErrorColor(),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      _isHandlingPurchaseResult = false;
      debugPrint('[Rewards] 🔓 Purchase result handling complete - guard released');
    }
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



  @override
  Widget build(BuildContext context) {
    // Show loading screen until state manager is ready
    if (_rewardsStateManager == null || !_isInitialized) {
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
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                color: AppTheme.lightTheme.primaryColor,
              ),
              SizedBox(height: 2.h),
              Text(
                'Loading rewards...',
                style: AppTheme.lightTheme.textTheme.bodyLarge?.copyWith(
                  color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    print('Rewards: Building - hasData: ${_rewardsStateManager!.hasData}, isLoading: ${_rewardsStateManager!.isLoading}');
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
          // Debug buttons for testing welcome gift creation
          if (kDebugMode) ...[
            IconButton(
              onPressed: () async {
                try {
                  await UserRewardsService.forceCreateWelcomeGift();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Welcome gift created!'),
                      backgroundColor: AppTheme.getSuccessColor(),
                    ),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error creating welcome gift: $e'),
                      backgroundColor: AppTheme.getErrorColor(),
                    ),
                  );
                }
              },
              icon: CustomIconWidget(
                iconName: 'star',
                color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
                size: 24,
              ),
            ),
            IconButton(
              onPressed: () async {
                try {
                  final success = await UserRewardsService.ensureWelcomeGiftForPremiumUser();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(success ? 'Welcome gift ensured!' : 'Welcome gift already exists'),
                      backgroundColor: success ? AppTheme.getSuccessColor() : Colors.orange,
                    ),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: AppTheme.getErrorColor(),
                    ),
                  );
                }
              },
              icon: CustomIconWidget(
                iconName: 'gift',
                color: AppTheme.lightTheme.appBarTheme.foregroundColor!,
                size: 24,
              ),
            ),
          ],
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
        child: Column(
          children: [
            // Premium Welcome Banner
            if (_showPremiumWelcomeBanner)
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.getSuccessColor(),
                      AppTheme.getSuccessColor().withValues(alpha: 0.8),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.celebration,
                      color: Colors.white,
                      size: 24,
                    ),
                    SizedBox(width: 3.w),
                    Expanded(
                      child: Text(
                        'Premium unlocked! Welcome to ProsperPro Premium!',
                        style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _showPremiumWelcomeBanner = false;
                        });
                      },
                      icon: Icon(
                        Icons.close,
                        color: Colors.white.withValues(alpha: 0.8),
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            
            // Main Content
            Expanded(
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
          ],
        ),
      ),
    );
  }

  Widget _buildGatedWrapper({required Widget child}) {
    return buildPremiumOverlayWithDialog(
      child: child,
      isPremium: _isPremiumMember,
      context: context,
      returnRoute: AppRoutes.rewards,
    );
  }

  Widget _buildAchievementsTab() {
    if (_rewardsStateManager == null || !_isInitialized) {
      return Center(
        child: CircularProgressIndicator(
          color: AppTheme.lightTheme.primaryColor,
        ),
      );
    }
    
    // Check if data is available
    if (_rewardsStateManager!.isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: AppTheme.lightTheme.primaryColor,
        ),
      );
    }

    if (!_rewardsStateManager!.hasData) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.refresh,
              size: 48,
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
            SizedBox(height: 2.h),
            Text(
              'No rewards data available',
              style: AppTheme.lightTheme.textTheme.bodyLarge?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 1.h),
            ElevatedButton(
              onPressed: _refreshData,
              child: Text('Retry'),
            ),
          ],
        ),
      );
    }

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
                  '${_rewardsStateManager!.totalPoints}',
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
          
          ..._rewardsStateManager!.achievements.map<Widget>((achievement) {
            final isCompleted = achievement.isCompleted;
            final hasProgress = achievement.progress != null;
            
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
                          iconName: achievement.icon,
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
                              achievement.name,
                              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              achievement.description,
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
                          '${achievement.points} pts',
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
                      value: achievement.progress! / 100,
                      backgroundColor: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.lightTheme.primaryColor,
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      '${achievement.progress}% Complete',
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
                          'Completed on ${achievement.completedDate?.toIso8601String().split('T')[0] ?? 'Unknown'}',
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
    if (_rewardsStateManager == null || !_isInitialized) {
      return Center(
        child: CircularProgressIndicator(
          color: AppTheme.lightTheme.primaryColor,
        ),
      );
    }
    
    // Check if data is available
    if (_rewardsStateManager!.isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: AppTheme.lightTheme.primaryColor,
        ),
      );
    }

    if (!_rewardsStateManager!.hasData) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.refresh,
              size: 48,
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
            SizedBox(height: 2.h),
            Text(
              'No rewards data available',
              style: AppTheme.lightTheme.textTheme.bodyLarge?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 1.h),
            ElevatedButton(
              onPressed: _refreshData,
              child: Text('Retry'),
            ),
          ],
        ),
      );
    }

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
          ..._rewardsStateManager!.rewards.map<Widget>((reward) {
            final requiresPremium = reward.requiresPremium;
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
                          iconName: reward.icon,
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
                                  reward.name,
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
                              reward.partner,
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              reward.description,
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
                              '${reward.points} pts',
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
                                    content: Text('Redeeming ${reward.name}...'),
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
    if (_rewardsStateManager == null || !_isInitialized) {
      return Center(
        child: CircularProgressIndicator(
          color: AppTheme.lightTheme.primaryColor,
        ),
      );
    }
    
    // Check if data is available
    if (_rewardsStateManager!.isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: AppTheme.lightTheme.primaryColor,
        ),
      );
    }

    if (!_rewardsStateManager!.hasData) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.refresh,
              size: 48,
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              ),
            SizedBox(height: 2.h),
            Text(
              'No rewards data available',
              style: AppTheme.lightTheme.textTheme.bodyLarge?.copyWith(
                color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 1.h),
            ElevatedButton(
              onPressed: _refreshData,
              child: Text('Retry'),
            ),
          ],
        ),
      );
    }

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
          ..._rewardsStateManager!.activities.map<Widget>((activity) {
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
                  if (activity.url != null) {
                    _launchURL(activity.url!);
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
                          color: _getActivityColor(activity.type).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomIconWidget(
                          iconName: activity.icon,
                          color: _getActivityColor(activity.type),
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activity.name,
                              style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              activity.partner,
                              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.lightTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              activity.description,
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
                          color: _getActivityColor(activity.type).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Free',
                          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                            color: _getActivityColor(activity.type),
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

}
