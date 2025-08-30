import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import '../core/app_export.dart';

/// Widget that displays the current data source (mock/real) to users
/// Shows whether they're seeing demo data or live data
class DataSourceIndicator extends StatelessWidget {
  final String dataSource;
  final bool isLoading;
  final String? error;
  final VoidCallback? onTap;

  const DataSourceIndicator({
    super.key,
    required this.dataSource,
    this.isLoading = false,
    this.error,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.5.h),
        decoration: BoxDecoration(
          color: _getBackgroundColor(),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _getBorderColor(),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _getIcon(),
              color: _getIconColor(),
              size: 14,
            ),
            SizedBox(width: 1.w),
            Text(
              _getDisplayText(),
              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                color: _getTextColor(),
                fontWeight: FontWeight.w600,
                fontSize: 10.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Get background color based on data source and state
  Color _getBackgroundColor() {
    if (isLoading) {
      return AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1);
    }
    
    if (error != null) {
      return AppTheme.getErrorColor().withValues(alpha: 0.1);
    }
    
    switch (dataSource.toLowerCase()) {
      case 'real':
        return AppTheme.getSuccessColor().withValues(alpha: 0.1);
      case 'mock':
      default:
        return AppTheme.lightTheme.colorScheme.secondaryContainer.withValues(alpha: 0.1);
    }
  }

  /// Get border color based on data source and state
  Color _getBorderColor() {
    if (isLoading) {
      return AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.3);
    }
    
    if (error != null) {
      return AppTheme.getErrorColor().withValues(alpha: 0.3);
    }
    
    switch (dataSource.toLowerCase()) {
      case 'real':
        return AppTheme.getSuccessColor().withValues(alpha: 0.3);
      case 'mock':
      default:
        return AppTheme.lightTheme.colorScheme.secondary.withValues(alpha: 0.3);
    }
  }

  /// Get icon color based on data source and state
  Color _getIconColor() {
    if (isLoading) {
      return AppTheme.lightTheme.colorScheme.primary;
    }
    
    if (error != null) {
      return AppTheme.getErrorColor();
    }
    
    switch (dataSource.toLowerCase()) {
      case 'real':
        return AppTheme.getSuccessColor();
      case 'mock':
      default:
        return AppTheme.lightTheme.colorScheme.secondary;
    }
  }

  /// Get text color based on data source and state
  Color _getTextColor() {
    if (isLoading) {
      return AppTheme.lightTheme.colorScheme.primary;
    }
    
    if (error != null) {
      return AppTheme.getErrorColor();
    }
    
    switch (dataSource.toLowerCase()) {
      case 'real':
        return AppTheme.getSuccessColor();
      case 'mock':
      default:
        return AppTheme.lightTheme.colorScheme.secondary;
    }
  }

  /// Get icon based on data source and state
  IconData _getIcon() {
    if (isLoading) {
      return Icons.refresh;
    }
    
    if (error != null) {
      return Icons.error_outline;
    }
    
    switch (dataSource.toLowerCase()) {
      case 'real':
        return Icons.radio_button_checked;
      case 'mock':
      default:
        return Icons.smart_toy;
    }
  }

  /// Get display text based on data source and state
  String _getDisplayText() {
    if (isLoading) {
      return 'Loading...';
    }
    
    if (error != null) {
      return 'Error';
    }
    
    switch (dataSource.toLowerCase()) {
      case 'real':
        return 'Live Data';
      case 'mock':
      default:
        return 'Demo Data';
    }
  }
}

/// Enhanced data source indicator with animation and more details
class EnhancedDataSourceIndicator extends StatefulWidget {
  final String dataSource;
  final bool isLoading;
  final String? error;
  final VoidCallback? onTap;
  final bool showDetails;

  const EnhancedDataSourceIndicator({
    super.key,
    required this.dataSource,
    this.isLoading = false,
    this.error,
    this.onTap,
    this.showDetails = false,
  });

  @override
  State<EnhancedDataSourceIndicator> createState() => _EnhancedDataSourceIndicatorState();
}

class _EnhancedDataSourceIndicatorState extends State<EnhancedDataSourceIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () {
            if (widget.onTap != null) {
              widget.onTap!();
            } else if (widget.showDetails) {
              setState(() {
                _isExpanded = !_isExpanded;
              });
              if (_isExpanded) {
                _animationController.forward();
              } else {
                _animationController.reverse();
              }
            }
          },
          child: AnimatedBuilder(
            animation: _scaleAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: DataSourceIndicator(
                  dataSource: widget.dataSource,
                  isLoading: widget.isLoading,
                  error: widget.error,
                ),
              );
            },
          ),
        ),
        if (widget.showDetails && _isExpanded) ...[
          SizedBox(height: 1.h),
          _buildDetailsCard(),
        ],
      ],
    );
  }

  Widget _buildDetailsCard() {
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.lightTheme.colorScheme.outline.withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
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
                Icons.info_outline,
                color: AppTheme.lightTheme.colorScheme.primary,
                size: 16,
              ),
              SizedBox(width: 1.w),
              Text(
                'Data Source Info',
                style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.lightTheme.colorScheme.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 1.h),
          Text(
            _getDetailedDescription(),
            style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (widget.dataSource.toLowerCase() == 'mock') ...[
            SizedBox(height: 1.h),
            Container(
              padding: EdgeInsets.all(2.w),
              decoration: BoxDecoration(
                color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.star,
                    color: AppTheme.lightTheme.colorScheme.primary,
                    size: 14,
                  ),
                  SizedBox(width: 1.w),
                  Expanded(
                    child: Text(
                      'Upgrade to Premium to unlock your real financial data and personalized achievements!',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _getDetailedDescription() {
    if (widget.isLoading) {
      return 'Fetching the latest rewards data from your account...';
    }
    
    if (widget.error != null) {
      return 'There was an error loading your data. Showing demo data as a fallback.';
    }
    
    switch (widget.dataSource.toLowerCase()) {
      case 'real':
        return 'You are viewing live data from your ProsperPro account. All achievements, rewards, and activities are based on your actual financial progress.';
      case 'mock':
      default:
        return 'You are viewing demonstration data to show what the rewards system looks like. This includes sample achievements, rewards, and activities.';
    }
  }
}
