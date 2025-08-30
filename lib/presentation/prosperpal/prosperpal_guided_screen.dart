import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import 'prosperpal_analysis_screen.dart';
import '../common/premium_upgrade_dialog.dart';

class ProsperPalGuidedScreen extends StatefulWidget {
  const ProsperPalGuidedScreen({super.key});

  @override
  State<ProsperPalGuidedScreen> createState() => _ProsperPalGuidedScreenState();
}

class _ProsperPalGuidedScreenState extends State<ProsperPalGuidedScreen> {
  String? _goal;
  String? _option;
  String _preference = 'faster'; // 'faster' | 'affordable'
  bool _showResult = false;

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.lightTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ProsperPal (Guided A.I.)'),
        backgroundColor: const Color(0xFF70A1C0),
      ),
      body: _buildGatedWrapper(
        child: Column(
          children: [
            // Mascot header (reusing the same visual identity)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: const Color(0xFF70A1C0).withValues(alpha: 0.08),
                border: Border(bottom: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.2))),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF70A1C0).withValues(alpha: 0.3)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/images/ProsperPal.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(Icons.smart_toy, color: Color(0xFF70A1C0)),
                    ),
                  ),
                  SizedBox(width: 3.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ProsperPal', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        Text('Select a goal and I\'ll guide you step‑by‑step', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(4.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Step 1 · Choose a goal', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    SizedBox(height: 1.5.h),
                    Wrap(
                      spacing: 3.w,
                      runSpacing: 1.2.h,
                      children: [
                        _bigOption('Pay off debt'),
                        _bigOption('Build emergency fund'),
                        _bigOption('Optimize budget'),
                        _bigOption('Improve credit'),
                        // _bigOption('Plan investments'), // Temporarily disabled - metrics need refinement
                        // _bigOption('Understand cash flow'), // Temporarily disabled - metrics need refinement
                      ],
                    ),

                    SizedBox(height: 3.h),
                    Text('Step 2 · Customize', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    SizedBox(height: 1.5.h),
                    if (_goal != null)
                      _buildCustomization(theme),

                    SizedBox(height: 3.h),
                    if (_showResult) _buildResult(theme),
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
    final isPremium = EntitlementsService.instance.isPremium.value;
    if (isPremium) return child;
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
                    onPressed: () => showPremiumUpgradeDialog(context, returnRoute: AppRoutes.prosperPal),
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

  Widget _bigOption(String label) {
    final selected = _goal == label;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _goal = label;
          _option = null;
          _showResult = false;
        });
      },
    );
  }

  Widget _buildCustomization(ThemeData theme) {
    List<String> opts;
    switch (_goal) {
      case 'Pay off debt':
        opts = ['Avalanche (highest APR)', 'Snowball (smallest balance)', 'Hybrid', 'Custom'];
        break;
      case 'Build emergency fund':
        opts = ['Starter (\$1k)', '3 months', '6 months', '12 months'];
        break;
      case 'Optimize budget':
        opts = ['50/30/20', 'Zero‑based', 'Envelope', 'Essentials‑Only'];
        break;
      case 'Improve credit':
        opts = ['Reduce utilization', 'On‑time automation', 'Dispute errors', 'Mix & age'];
        break;
      // case 'Plan investments': // Temporarily disabled
      //   opts = ['401(k) match first', 'Roth IRA focus', 'Target‑date funds', 'Index ETFs'];
      //   break;
      // case 'Understand cash flow': // Temporarily disabled
      default:
        opts = ['Monthly view', 'Weekly view', 'By category', 'By merchant'];
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 2.w,
          runSpacing: 1.2.h,
          children: opts.map((o) => ChoiceChip(
            label: Text(o),
            selected: _option == o,
            onSelected: (_) => setState(() { _option = o; _showResult = true; }),
          )).toList(),
        ),
        SizedBox(height: 1.5.h),
        Text('Preference', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        SizedBox(height: 0.6.h),
        Wrap(
          spacing: 2.w,
          children: [
            ChoiceChip(
              label: const Text('Faster payoff'),
              selected: _preference == 'faster',
              onSelected: (_) => setState(() => _preference = 'faster'),
            ),
            ChoiceChip(
              label: const Text('More affordable'),
              selected: _preference == 'affordable',
              onSelected: (_) => setState(() => _preference = 'affordable'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResult(ThemeData theme) {
    final goal = _goal ?? 'your finances';
    final opt = _option ?? '';
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Step 3 · Recommended plan', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          SizedBox(height: 1.h),
          Text('Goal: $goal${opt.isNotEmpty ? ' · $opt' : ''}'),
          SizedBox(height: 1.h),
          const Divider(),
          SizedBox(height: 1.h),
          Text('Next steps:', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          SizedBox(height: 0.8.h),
          _bullet('Set aside a fixed monthly amount toward this goal.'),
          _bullet('Automate payments/contributions on payday.'),
          _bullet('Review progress every 30 days and adjust.'),
          SizedBox(height: 1.4.h),
          Row(
            children: [
              ElevatedButton(
                onPressed: () {
                  // Debug logging to trace the issue
                  print('🔍 [DEBUG] Show Analysis button pressed');
                  print('🔍 [DEBUG] Current goal: $_goal');
                  print('🔍 [DEBUG] Current option: $_option');
                  
                  try {
                    final goal = _goal ?? 'your finances';
                    final strategy = _option ?? '';
                    
                    print('🔍 [DEBUG] Passing to analysis screen - Goal: "$goal", Strategy: "$strategy"');
                    
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ProsperPalAnalysisScreen(
                          goal: goal,
                          strategy: strategy,
                          preference: _preference,
                        ),
                      ),
                    );
                    
                    print('🔍 [DEBUG] Navigation completed successfully');
                  } catch (e, stackTrace) {
                    print('❌ [ERROR] Navigation failed: $e');
                    print('❌ [ERROR] Stack trace: $stackTrace');
                    
                    // Show user-friendly error message
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to open analysis: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF70A1C0), foregroundColor: Colors.white),
                child: const Text('Show Analysis'),
              ),
              // SizedBox(width: 2.w),
              // OutlinedButton(onPressed: () {}, child: const Text('Share')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bullet(String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('• '),
      Expanded(child: Text(text)),
    ],
  );
}


