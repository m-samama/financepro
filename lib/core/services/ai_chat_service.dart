import 'dart:async';

/// A minimal chat service abstraction used by ProsperPal.
///
/// For the MVP we return mocked responses locally so the UI can ship
/// immediately. Later, replace the implementation of [sendMessage]
/// with a secure server-side proxy (e.g., Firebase Callable Function)
/// that talks to OpenAI/Vertex with finance-only guardrails.
class AiChatService {
  AiChatService._internal();
  static final AiChatService instance = AiChatService._internal();

  /// Sends a message with optional short history and returns an assistant reply.
  /// - [history] contains prior exchanges (oldest first). This is a light
  ///   scaffold; server-side implementations should apply strict system prompts
  ///   and finance-only policies.
  Future<String> sendMessage({required List<String> history, required String userMessage}) async {
    // Simulate network latency so the typing indicator is visible.
    await Future.delayed(const Duration(milliseconds: 900));

    // Extremely simple finance-focused mock. Replace with real inference later.
    final lower = userMessage.toLowerCase();
    if (lower.contains('debt') || lower.contains('payoff')) {
      return 'A solid approach is the “debt avalanche”: pay minimums on all accounts and direct every extra dollar to the highest APR. Once that account is paid, roll the freed payment into the next highest APR. Want me to estimate a payoff timeline?';
    }
    if (lower.contains('budget') || lower.contains('spending')) {
      return 'Try a 50/30/20 baseline: 50% needs, 30% wants, 20% savings/debt payoff. We can tailor those ratios based on your fixed obligations and goals.';
    }
    if (lower.contains('emergency') || lower.contains('safety')) {
      return 'Aim for an emergency fund of 3–6 months of essential expenses. If you have variable income, lean closer to 6 months.';
    }
    if (lower.contains('invest') || lower.contains('401k') || lower.contains('roth')) {
      return 'General rule: capture employer 401(k) match first, then consider Roth IRA contributions. After that, taxable brokerage for flexible goals. Allocation depends on horizon and risk tolerance.';
    }

    return 'I can help with payoff plans, budgeting, emergency funds, and investment basics. Tell me your top priority, and I’ll suggest next steps.';
  }
}


