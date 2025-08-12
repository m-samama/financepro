import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeService extends ChangeNotifier {
  static const String _themeKey = 'app_theme_mode';
  
  // Singleton instance
  static final ThemeService _instance = ThemeService._internal();
  factory ThemeService() => _instance;
  ThemeService._internal();
  
  ThemeMode _themeMode = ThemeMode.system;
  
  ThemeMode get themeMode => _themeMode;
  
  // Get the current theme mode as a string for display
  String get themeModeString {
    switch (_themeMode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }
  
  // Initialize theme from saved preferences
  Future<void> initializeTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTheme = prefs.getString(_themeKey);
      
      if (savedTheme != null) {
        switch (savedTheme) {
          case 'light':
            _themeMode = ThemeMode.light;
            break;
          case 'dark':
            _themeMode = ThemeMode.dark;
            break;
          case 'system':
          default:
            _themeMode = ThemeMode.system;
            break;
        }
      }
      notifyListeners();
    } catch (e) {
      // If there's an error, default to system theme
      _themeMode = ThemeMode.system;
      notifyListeners();
    }
  }
  
  // Set theme mode and save to preferences
  Future<void> setThemeMode(ThemeMode mode) async {
    print('ThemeService: Setting theme mode to $mode');
    if (_themeMode == mode) {
      print('ThemeService: Theme mode already set to $mode, skipping');
      return;
    }
    
    _themeMode = mode;
    print('ThemeService: Theme mode updated to $mode, notifying listeners');
    notifyListeners();
    
    try {
      final prefs = await SharedPreferences.getInstance();
      String themeString;
      
      switch (mode) {
        case ThemeMode.light:
          themeString = 'light';
          break;
        case ThemeMode.dark:
          themeString = 'dark';
          break;
        case ThemeMode.system:
          themeString = 'system';
          break;
      }
      
      await prefs.setString(_themeKey, themeString);
      print('ThemeService: Theme preference saved as "$themeString"');
    } catch (e) {
      // Handle error silently - theme will still work for current session
      print('Error saving theme preference: $e');
    }
  }
  
  // Set theme mode from string (for UI)
  Future<void> setThemeModeFromString(String themeString) async {
    ThemeMode mode;
    
    switch (themeString.toLowerCase()) {
      case 'light':
        mode = ThemeMode.light;
        break;
      case 'dark':
        mode = ThemeMode.dark;
        break;
      case 'system':
      default:
        mode = ThemeMode.system;
        break;
    }
    
    await setThemeMode(mode);
  }
}
