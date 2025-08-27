import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

enum ChatMode { freeText, guided }

/// Provides the current ProsperPal chat mode, with a Remote Config key
/// (prosperpal_mode) and SharedPreferences fallback. Defaults to guided.
class ProsperPalModeProvider extends ValueNotifier<ChatMode> {
  ProsperPalModeProvider._internal(ChatMode initial) : super(initial);

  static ProsperPalModeProvider? _instance;
  static ProsperPalModeProvider get instance => _instance ??= ProsperPalModeProvider._internal(ChatMode.guided);

  static const String _prefsKey = 'prosperpal_mode';
  static const String _rcKey = 'prosperpal_mode';

  Future<void> load() async {
    // 1) Try Remote Config
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(hours: 1),
      ));
      await rc.fetchAndActivate();
      final val = rc.getString(_rcKey).trim();
      if (val.isNotEmpty) {
        _apply(val);
        await _persist(val);
        return;
      }
    } catch (_) {}

    // 2) Fallback to SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_prefsKey);
      if (val != null && val.isNotEmpty) {
        _apply(val);
        return;
      }
    } catch (_) {}

    // 3) Default
    value = ChatMode.guided;
  }

  Future<void> overrideForDebug(ChatMode mode) async {
    value = mode;
    await _persist(mode == ChatMode.freeText ? 'freeText' : 'guided');
  }

  void _apply(String raw) {
    if (raw.toLowerCase() == 'freetext') {
      value = ChatMode.freeText;
    } else {
      value = ChatMode.guided;
    }
  }

  Future<void> _persist(String s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, s);
    } catch (_) {}
  }
}


