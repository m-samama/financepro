import 'package:flutter/material.dart';
import '../core/navigation.dart';

class TopBanner {
  TopBanner._();

  static OverlayEntry? _current;

  static void showSuccess(String message) {
    _show(message, const Color(0xFF2E7D32));
  }

  static void showError(String message) {
    _show(message, const Color(0xFFB00020));
  }

  static void _show(String message, Color background) {
    final context = AppNavigator.key.currentContext;
    if (context == null) return;

    _current?.remove();
    _current = OverlayEntry(
      builder: (_) => SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.only(top: 12, left: 12, right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    background.value == const Color(0xFF2E7D32).value
                        ? Icons.check_circle
                        : Icons.error_outline,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_current!);
    Future.delayed(const Duration(seconds: 2), () {
      _current?.remove();
      _current = null;
    });
  }
}


