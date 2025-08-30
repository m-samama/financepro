import 'package:flutter/material.dart';

import '../../core/services/prosperpal_mode_provider.dart';
import 'prosperpal_screen.dart';
import 'prosperpal_guided_screen.dart';

/// Entry wrapper that decides which ProsperPal mode to show at runtime.
class ProsperPalEntry extends StatefulWidget {
  const ProsperPalEntry({super.key});

  @override
  State<ProsperPalEntry> createState() => _ProsperPalEntryState();
}

class _ProsperPalEntryState extends State<ProsperPalEntry> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    ProsperPalModeProvider.instance.load().whenComplete(() {
      if (mounted) setState(() { _loaded = true; });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final mode = ProsperPalModeProvider.instance.value;
    assert(() {
      // ignore: avoid_print
      print('[ProsperPalEntry] resolved mode = $mode');
      return true;
    }());
    
    switch (mode) {
      case ChatMode.freeText:
        return const ProsperPalScreen();
      case ChatMode.guided:
        return const ProsperPalGuidedScreen();
    }
  }
}


