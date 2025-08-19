import 'package:flutter/material.dart';
import '../../core/app_export.dart';

class ProsperPalPlaceholder extends StatelessWidget {
  const ProsperPalPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final isPremium = EntitlementsService.instance.isPremium.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ProsperPal (AI)'),
        backgroundColor: const Color(0xFF70A1C0),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: isPremium
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.smart_toy, size: 48, color: Colors.teal),
                    const SizedBox(height: 12),
                    Text(
                      'ProsperPal is coming soon!',
                      style: AppTheme.lightTheme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'As a Premium member, you will get early access to our AI assistant for personalized insights.',
                      style: AppTheme.lightTheme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock, size: 48, color: Colors.amber),
                    const SizedBox(height: 12),
                    Text(
                      'Premium Required',
                      style: AppTheme.lightTheme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'ProsperPal is available to Premium members. Upgrade to unlock.',
                      style: AppTheme.lightTheme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Redirecting to Premium upgrade...'),
                          backgroundColor: AppTheme.lightTheme.colorScheme.primary,
                        ),
                      ),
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
    );
  }
}


