import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:sizer/sizer.dart';
import '../core/app_export.dart';

/// Debug panel for testing data switching functionality
/// Only visible in debug mode
class DataSourceDebugPanel extends StatefulWidget {
  final VoidCallback? onRefresh;
  final VoidCallback? onToggleDataSource;

  const DataSourceDebugPanel({
    super.key,
    this.onRefresh,
    this.onToggleDataSource,
  });

  @override
  State<DataSourceDebugPanel> createState() => _DataSourceDebugPanelState();
}

class _DataSourceDebugPanelState extends State<DataSourceDebugPanel> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    // Only show in debug mode
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: EdgeInsets.all(2.w),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          GestureDetector(
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
            },
            child: Container(
              padding: EdgeInsets.all(2.w),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.2),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.bug_report,
                    color: Colors.orange,
                    size: 16,
                  ),
                  SizedBox(width: 1.w),
                  Text(
                    'DEBUG: Data Source Panel',
                    style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.orange,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          
          // Expanded content
          if (_isExpanded) ...[
            Container(
              padding: EdgeInsets.all(2.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDebugInfo(),
                  SizedBox(height: 2.h),
                  _buildDebugActions(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDebugInfo() {
    final stateManager = RewardsStateManager.instance;
    final dataProvider = RewardsDataProvider.instance;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Current State:',
          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: Colors.orange,
          ),
        ),
        SizedBox(height: 1.h),
        _buildDebugRow('Premium Status', stateManager.isPremium ? 'Premium' : 'Free'),
        _buildDebugRow('Data Source', stateManager.dataSource),
        _buildDebugRow('Loading', stateManager.isLoading ? 'Yes' : 'No'),
        _buildDebugRow('Has Data', stateManager.hasData ? 'Yes' : 'No'),
        _buildDebugRow('Error', stateManager.error ?? 'None'),
        _buildDebugRow('Cache Valid', dataProvider.needsRefresh ? 'No' : 'Yes'),
        if (dataProvider.cacheAge != null)
          _buildDebugRow('Cache Age', '${dataProvider.cacheAge!.inSeconds}s'),
        _buildDebugRow('Data Counts', _getDataCounts(stateManager)),
      ],
    );
  }

  Widget _buildDebugRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 0.5.h),
      child: Row(
        children: [
          SizedBox(
            width: 20.w,
            child: Text(
              '$label:',
              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                color: Colors.orange.withValues(alpha: 0.8),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                color: Colors.orange,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getDataCounts(RewardsStateManager stateManager) {
    if (!stateManager.hasData) return 'No data';
    
    final data = stateManager.currentData!;
    return '${data.achievements.length}A, ${data.availableRewards.length}R, ${data.recentActivities.length}Act';
  }

  Widget _buildDebugActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Debug Actions:',
          style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: Colors.orange,
          ),
        ),
        SizedBox(height: 1.h),
        Wrap(
          spacing: 2.w,
          runSpacing: 1.h,
          children: [
            _buildDebugButton(
              'Refresh Data',
              Icons.refresh,
              () {
                widget.onRefresh?.call();
                RewardsStateManager.instance.refreshData();
              },
            ),
            _buildDebugButton(
              'Clear Cache',
              Icons.clear_all,
              () {
                RewardsDataProvider.instance.clearCache();
                setState(() {});
              },
            ),
            _buildDebugButton(
              'Force Mock',
              Icons.smart_toy,
              () {
                // Simulate non-premium state
                print('DEBUG: Simulating non-premium state');
                setState(() {});
              },
            ),
            _buildDebugButton(
              'Force Real',
              Icons.radio_button_checked,
              () {
                // Simulate premium state
                print('DEBUG: Simulating premium state');
                setState(() {});
              },
            ),
            _buildDebugButton(
              'Show Status',
              Icons.info,
              () {
                _showServiceStatus();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDebugButton(String label, IconData icon, VoidCallback onPressed) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 14),
      label: Text(
        label,
        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
          fontSize: 9.sp,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.orange.withValues(alpha: 0.2),
        foregroundColor: Colors.orange,
        padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 1.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  void _showServiceStatus() {
    final stateManager = RewardsStateManager.instance;
    final dataProvider = RewardsDataProvider.instance;
    
    final status = {
      ...stateManager.getServiceStatus(),
      ...dataProvider.getServiceStatus(),
    };

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Service Status'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: status.entries.map((entry) {
              return Padding(
                padding: EdgeInsets.only(bottom: 0.5.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.orange,
                      ),
                    ),
                    Text(
                      entry.value.toString(),
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// Simple debug indicator for production builds
class DataSourceDebugIndicator extends StatelessWidget {
  final String dataSource;
  final bool isLoading;

  const DataSourceDebugIndicator({
    super.key,
    required this.dataSource,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    // Only show in debug mode
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1.w, vertical: 0.25.h),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: Text(
        isLoading ? 'LOADING' : dataSource.toUpperCase(),
        style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
          color: Colors.orange,
          fontWeight: FontWeight.w600,
          fontSize: 8.sp,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
