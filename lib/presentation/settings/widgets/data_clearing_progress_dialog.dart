import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import '../../../core/app_export.dart';
import '../../../core/services/data_clearing_service.dart';
import '../../../core/services/entitlements_service.dart';
import '../../../core/services/account_storage_service.dart';
import '../../../core/services/transaction_service.dart';

/// Beautiful progress dialog that shows real-time data clearing progress
/// Features animations, detailed status updates, and completion reporting
class DataClearingProgressDialog extends StatefulWidget {
  const DataClearingProgressDialog({Key? key}) : super(key: key);

  @override
  State<DataClearingProgressDialog> createState() => _DataClearingProgressDialogState();
}

class _DataClearingProgressDialogState extends State<DataClearingProgressDialog>
    with TickerProviderStateMixin {
  late AnimationController _scaleController;
  late AnimationController _pulseController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _pulseAnimation;
  
  final DataClearingService _dataClearingService = DataClearingService.instance;
  DataClearingReport? _report;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _startDataClearing();
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  /// Setup animations for the progress dialog
  void _setupAnimations() {
    // Scale animation for the main container
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.easeOutBack,
    ));

    // Pulse animation for the icon
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    // Start animations
    _scaleController.forward();
    _pulseController.repeat(reverse: true);
  }

  /// Start the data clearing process
  Future<void> _startDataClearing() async {
    try {
      final report = await _dataClearingService.clearAllUserData();
      
      // Reset UI state and services during the process
      await _resetUIStateAndServices();
      
      if (mounted) {
        setState(() {
          _report = report;
        });
        
        // If successful, let user tap "Done" button to navigate
        // Commented out automatic navigation - user controls when to proceed
        // if (report.success) {
        //   await Future.delayed(const Duration(seconds: 2));
        //   if (mounted) {
        //     Navigator.of(context).pushNamedAndRemoveUntil(
        //       '/dashboard',
        //       (route) => false,
        //     );
        //   }
        // }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _report = DataClearingReport()
            ..success = false
            ..error = e.toString();
        });
      }
    }
  }

  /// Reset UI state and services to default
  Future<void> _resetUIStateAndServices() async {
    try {
      // Reset EntitlementsService to Standard Member
      try {
        await EntitlementsService.instance.resetOnLogout();
      } catch (_) {}
      
      // Clear AccountStorageService cache
      try {
        await AccountStorageService.clearAllAccounts();
      } catch (_) {}
      
      // Clear TransactionService cache
      try {
        await TransactionService.clearAllTransactions();
      } catch (_) {}
      
    } catch (e) {
      debugPrint('Error resetting UI state: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Container(
            width: 90.w,
            constraints: BoxConstraints(
              maxHeight: 70.h, // Reduced to prevent overflow
            ),
            decoration: BoxDecoration(
              color: AppTheme.lightTheme.colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildProgressSection(),
                        if (_report != null) _buildCompletionDetails(),
                      ],
                    ),
                  ),
                ),
                _buildActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Build the header section with title and icon
  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.all(5.w),
      decoration: BoxDecoration(
        color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(3.w),
            decoration: BoxDecoration(
              color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ScaleTransition(
              scale: _pulseAnimation,
              child: Icon(
                Icons.cleaning_services_rounded,
                color: AppTheme.lightTheme.colorScheme.primary,
                size: 28,
              ),
            ),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Clearing All Data',
                  style: AppTheme.lightTheme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.lightTheme.colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: 0.5.h),
                Text(
                  'Please wait while we securely remove your data...',
                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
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

  /// Build the progress section with real-time updates
  Widget _buildProgressSection() {
    return Padding(
      padding: EdgeInsets.all(5.w),
      child: Column(
        children: [
          // Progress bar
          ValueListenableBuilder<double>(
            valueListenable: _dataClearingService.progress,
            builder: (context, progress, _) {
              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Progress',
                        style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${(progress * 100).toInt()}%',
                        style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.lightTheme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 2.h),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppTheme.lightTheme.colorScheme.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppTheme.lightTheme.colorScheme.primary,
                    ),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              );
            },
          ),
          
          SizedBox(height: 4.h),
          
          // Current operation
          ValueListenableBuilder<String>(
            valueListenable: _dataClearingService.currentOperation,
            builder: (context, operation, _) {
              if (operation.isEmpty) return const SizedBox.shrink();
              
              return Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.primaryContainer.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.lightTheme.colorScheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: AppTheme.lightTheme.colorScheme.primary,
                      size: 20,
                    ),
                    SizedBox(width: 3.w),
                    Expanded(
                      child: Text(
                        operation,
                        style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                          color: AppTheme.lightTheme.colorScheme.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          
          SizedBox(height: 3.h),
          
          // Current step
          ValueListenableBuilder<String>(
            valueListenable: _dataClearingService.currentStep,
            builder: (context, step, _) {
              if (step.isEmpty) return const SizedBox.shrink();
              
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: AppTheme.lightTheme.colorScheme.secondaryContainer.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.track_changes,
                      color: AppTheme.lightTheme.colorScheme.secondary,
                      size: 18,
                    ),
                    SizedBox(width: 3.w),
                    Text(
                      'Current Step: $step',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.lightTheme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Build completion details when data clearing is finished
  Widget _buildCompletionDetails() {
    if (_report == null) return const SizedBox.shrink();
    
    final report = _report!;
    final isSuccess = report.success;
    
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 5.w),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: isSuccess 
            ? AppTheme.getSuccessColor().withValues(alpha: 0.1)
            : AppTheme.getErrorColor().withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSuccess 
              ? AppTheme.getSuccessColor().withValues(alpha: 0.3)
              : AppTheme.getErrorColor().withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isSuccess ? Icons.check_circle : Icons.error,
                color: isSuccess ? AppTheme.getSuccessColor() : AppTheme.getErrorColor(),
                size: 24,
              ),
              SizedBox(width: 3.w),
              Text(
                isSuccess ? 'Data Clearing Complete!' : 'Data Clearing Failed',
                style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isSuccess ? AppTheme.getSuccessColor() : AppTheme.getErrorColor(),
                ),
              ),
            ],
          ),
          
          SizedBox(height: 2.h),
          
          // Simplified summary - no technical details
          Text(
            isSuccess 
                ? 'Your app has been successfully reset! All data has been cleared and you\'ll be taken to the dashboard to start fresh.'
                : 'There was an issue during the data clearing process. Please try again or contact support if the problem persists.',
            style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.lightTheme.colorScheme.onSurface,
            ),
          ),
          
          // Only show basic success/failure info, no technical details
          if (isSuccess) ...[
            SizedBox(height: 2.h),
            Container(
              padding: EdgeInsets.all(3.w),
              decoration: BoxDecoration(
                color: AppTheme.getSuccessColor().withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTheme.getSuccessColor().withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    color: AppTheme.getSuccessColor(),
                    size: 20,
                  ),
                  SizedBox(width: 3.w),
                  Expanded(
                    child: Text(
                      'Your user account remains active. You can now add new financial information and start fresh.',
                      style: AppTheme.lightTheme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.getSuccessColor(),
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

  /// Build action buttons
  Widget _buildActions() {
    return Padding(
      padding: EdgeInsets.all(5.w),
      child: Center(
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _report != null ? () {
              if (_report?.success == true) {
                // Navigate to dashboard and clear navigation stack
                Navigator.of(context).pop();
                Navigator.of(context).pushNamedAndRemoveUntil(
                  '/dashboard',
                  (route) => false,
                );
              } else {
                // Just close the dialog for failed operations
                Navigator.of(context).pop();
              }
            } : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _report?.success == true 
                  ? AppTheme.getSuccessColor()
                  : AppTheme.lightTheme.colorScheme.primary,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 3.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              _report?.success == true ? 'Done' : 'Close',
              style: AppTheme.lightTheme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
