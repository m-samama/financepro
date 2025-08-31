import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/services/ai_chat_service.dart';
import '../common/premium_upgrade_dialog.dart';
import '../../services/premium_upgrade_service.dart';

class ProsperPalScreen extends StatefulWidget {
  const ProsperPalScreen({super.key});

  @override
  State<ProsperPalScreen> createState() => _ProsperPalScreenState();
}

class _ProsperPalScreenState extends State<ProsperPalScreen> {
  final List<_ChatBubble> _messages = <_ChatBubble>[];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  bool _isPremiumMember = false; // Track premium status
  bool _showSuccessMessage = false; // Show success message after premium purchase

  @override
  void initState() {
    super.initState();
    _isPremiumMember = EntitlementsService.instance.isPremium.value;
    EntitlementsService.instance.isPremium.addListener(_onEntitlementChanged);
  }

  @override
  void dispose() {
    EntitlementsService.instance.isPremium.removeListener(_onEntitlementChanged);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onEntitlementChanged() {
    if (!mounted) return;
    
    final newPremiumStatus = EntitlementsService.instance.isPremium.value;
    final wasPremium = _isPremiumMember;
    
    setState(() {
      _isPremiumMember = newPremiumStatus;
      
      // Show success message if user just unlocked premium
      if (!wasPremium && newPremiumStatus) {
        _showSuccessMessage = true;
        
        // Hide success message after 4 seconds
        Future.delayed(const Duration(seconds: 4), () {
          if (mounted) {
            setState(() {
              _showSuccessMessage = false;
            });
          }
        });
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() {
      _isSending = true;
      _messages.add(_ChatBubble(text: text, fromUser: true, timestamp: DateTime.now()));
      _controller.clear();
    });

    // Auto-scroll to bottom after user message
    await Future.delayed(const Duration(milliseconds: 50));
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent + 120,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );

    final history = _messages.map((m) => (m.fromUser ? 'User: ' : 'AI: ') + m.text).toList();
    final reply = await AiChatService.instance.sendMessage(history: history, userMessage: text);

    setState(() {
      _messages.add(_ChatBubble(text: reply, fromUser: false, timestamp: DateTime.now()));
      _isSending = false;
    });

    await Future.delayed(const Duration(milliseconds: 50));
    if (mounted) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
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
                    onPressed: () async {
                      await PremiumUpgradeService.initiateUpgrade(
                        context,
                        returnRoute: AppRoutes.prosperPal,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Unlock Premium'),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Your own data will replace the sample data once you upgrade to Premium.',
                    style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.lightTheme;
    final isPremium = EntitlementsService.instance.isPremium.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isPremiumMember ? 'ProsperPal (AI)' : 'ProsperPal (AI) - Premium Required'),
        backgroundColor: const Color(0xFF70A1C0),
        // Explicitly add back button for navigation
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Colors.white,
          ),
          onPressed: () {
            // Ensure we can navigate back
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              // Fallback: navigate to dashboard if we can't pop
              Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
            }
          },
        ),
        actions: [
          // Show premium badge when unlocked
          if (_isPremiumMember)
            Container(
              margin: EdgeInsets.only(right: 4.w),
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
                    'Premium',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.amber,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: _buildGatedWrapper(
        child: Column(
          children: [
            // Success message banner (shown after premium purchase)
            if (_showSuccessMessage)
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: AppTheme.getSuccessColor().withValues(alpha: 0.1),
                  border: Border(
                    bottom: BorderSide(color: AppTheme.getSuccessColor().withValues(alpha: 0.3)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: AppTheme.getSuccessColor(),
                      size: 20,
                    ),
                    SizedBox(width: 2.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🎉 Premium Unlocked!',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppTheme.getSuccessColor(),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Welcome to ProsperPro Premium!',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.getSuccessColor(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            
            // Mascot header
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
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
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
                        Text('Your finance-focused AI assistant', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Welcome message for new premium users
            if (_isPremiumMember && _showSuccessMessage)
              Container(
                width: double.infinity,
                margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: AppTheme.getSuccessColor().withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.getSuccessColor().withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.celebration,
                          color: AppTheme.getSuccessColor(),
                          size: 20,
                        ),
                        SizedBox(width: 2.w),
                        Text(
                          'Welcome to ProsperPal Premium!',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.getSuccessColor(),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      'You now have full access to ProsperPal AI assistant. Start chatting to get personalized financial insights and guidance!',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.getSuccessColor(),
                      ),
                    ),
                  ],
                ),
              ),
            
            // Messages list
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final m = _messages[index];
                  return Align(
                    alignment: m.fromUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: EdgeInsets.only(bottom: 1.2.h),
                      padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.4.h),
                      constraints: BoxConstraints(maxWidth: 80.w),
                      decoration: BoxDecoration(
                        color: m.fromUser ? const Color(0xFF70A1C0) : theme.colorScheme.surface,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(12),
                          topRight: const Radius.circular(12),
                          bottomLeft: Radius.circular(m.fromUser ? 12 : 4),
                          bottomRight: Radius.circular(m.fromUser ? 4 : 12),
                        ),
                        border: m.fromUser ? null : Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.text,
                            style: m.fromUser
                                ? theme.textTheme.bodyMedium?.copyWith(color: Colors.white)
                                : theme.textTheme.bodyMedium,
                          ),
                          SizedBox(height: 0.6.h),
                          Text(
                            _formatTime(m.timestamp),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: m.fromUser ? Colors.white70 : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Composer
            SafeArea(
              top: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 1.h),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.2))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        enabled: isPremium && !_isSending,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Ask a finance question…',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(width: 2.w),
                    ElevatedButton.icon(
                      onPressed: (isPremium && !_isSending && _controller.text.trim().isNotEmpty) ? _send : null,
                      icon: _isSending ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send, size: 18),
                      label: const Text('Send'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF70A1C0),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    final suffix = t.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $suffix';
  }
}

class _ChatBubble {
  final String text;
  final bool fromUser;
  final DateTime timestamp;
  _ChatBubble({required this.text, required this.fromUser, required this.timestamp});
}


