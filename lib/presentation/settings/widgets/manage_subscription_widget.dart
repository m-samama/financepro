import 'package:flutter/material.dart';
import '../../../core/app_export.dart';
import '../manage_subscription_screen.dart';
import 'settings_section_widget.dart';

class ManageSubscriptionWidget extends StatelessWidget {
  const ManageSubscriptionWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: EntitlementsService.instance.isPremium,
      builder: (context, isPremium, child) {
        // Only show for premium users
        if (!isPremium) return const SizedBox.shrink();
        
        return SettingsSectionWidget(
          title: 'Subscription',
          children: [
            _buildManageSubscriptionItem(context),
          ],
        );
      },
    );
  }

  Widget _buildManageSubscriptionItem(BuildContext context) {
    final theme = AppTheme.lightTheme;
    
    return ListTile(
      leading: Icon(
        Icons.card_membership,
        color: theme.colorScheme.primary,
        size: 24,
      ),
      title: Text(
        'Manage Subscription',
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        'Upgrade, cancel, or view billing',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: () => _navigateToManageSubscription(context),
    );
  }

  void _navigateToManageSubscription(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ManageSubscriptionScreen(),
      ),
    );
  }
}
