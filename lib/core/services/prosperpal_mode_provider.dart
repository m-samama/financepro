import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

enum ChatMode { freeText, guided }

/// Provides the current ProsperPal chat mode, with a Remote Config key
/// (prosperpal_mode) and SharedPreferences fallback. Defaults to guided.
class ProsperPalModeProvider extends ValueNotifier<ChatMode> {
  ProsperPalModeProvider._internal(super.initial);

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
        minimumFetchInterval: kDebugMode ? Duration.zero : const Duration(hours: 1),
      ));
      await rc.fetchAndActivate();
      final val = rc.getString(_rcKey).trim();
      if (val.isNotEmpty) {
        _apply(val);
        await _persist(val);
        if (kDebugMode) {
          // Visible log in debug builds
          // ignore: avoid_print
          print('[ProsperPalModeProvider] RC value for $_rcKey = "$val" → resolved $value');
        }
        return;
      }
    } catch (_) {}

    // 2) Fallback to SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_prefsKey);
      if (val != null && val.isNotEmpty) {
        _apply(val);
        if (kDebugMode) {
          // ignore: avoid_print
          print('[ProsperPalModeProvider] Using SharedPreferences $_prefsKey = "$val" → resolved $value');
        }
        return;
      }
    } catch (_) {}

    // 3) Default
    value = ChatMode.guided;
    if (kDebugMode) {
      // ignore: avoid_print
      print('[ProsperPalModeProvider] No RC/prefs. Defaulting to $value');
    }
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


