import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class AuthService {
  static const String _userKey = 'user_data';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _authTokenKey = 'auth_token';

  // Check if user is logged in
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isLoggedInKey) ?? false;
  }

  // Get current user data
  static Future<Map<String, dynamic>?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userDataString = prefs.getString(_userKey);
    if (userDataString != null) {
      return json.decode(userDataString) as Map<String, dynamic>;
    }
    return null;
  }

  // Login user
  static Future<bool> login(String email, String password) async {
    try {
      // TODO: Replace with actual API call
      // For now, simulate a successful login with mock data
      await Future.delayed(Duration(seconds: 1)); // Simulate API delay
      
      final userData = {
        "id": 1,
        "name": "John Anderson",
        "email": email,
        "avatar": "default", // Start with default avatar
        "accountStatus": "Premium Member",
        "lastBackup": DateTime.now().toIso8601String(),
        "appVersion": "2.1.3"
      };

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, json.encode(userData));
      await prefs.setBool(_isLoggedInKey, true);
      await prefs.setString(_authTokenKey, 'mock_token_${DateTime.now().millisecondsSinceEpoch}');
      
      return true;
    } catch (e) {
      print('Login error: $e');
      return false;
    }
  }

  // Logout user
  static Future<bool> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
      await prefs.setBool(_isLoggedInKey, false);
      await prefs.remove(_authTokenKey);
      return true;
    } catch (e) {
      print('Logout error: $e');
      return false;
    }
  }

  // Update user profile
  static Future<bool> updateProfile(Map<String, dynamic> updatedUserData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, json.encode(updatedUserData));
      return true;
    } catch (e) {
      print('Profile update error: $e');
      return false;
    }
  }

  // Get auth token
  static Future<String?> getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_authTokenKey);
  }

  // Register new user
  static Future<bool> register(String name, String email, String password) async {
    try {
      // TODO: Replace with actual API call
      await Future.delayed(Duration(seconds: 1)); // Simulate API delay
      
      final userData = {
        "id": DateTime.now().millisecondsSinceEpoch,
        "name": name,
        "email": email,
        "avatar": "default", // Start with default avatar
        "accountStatus": "Free Member",
        "lastBackup": DateTime.now().toIso8601String(),
        "appVersion": "2.1.3"
      };

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, json.encode(userData));
      await prefs.setBool(_isLoggedInKey, true);
      await prefs.setString(_authTokenKey, 'mock_token_${DateTime.now().millisecondsSinceEpoch}');
      
      return true;
    } catch (e) {
      print('Registration error: $e');
      return false;
    }
  }

  // Change password
  static Future<bool> changePassword(String currentPassword, String newPassword) async {
    try {
      // TODO: Replace with actual API call
      await Future.delayed(Duration(seconds: 1)); // Simulate API delay
      return true;
    } catch (e) {
      print('Password change error: $e');
      return false;
    }
  }

  // Reset password
  static Future<bool> resetPassword(String email) async {
    try {
      // TODO: Replace with actual API call
      await Future.delayed(Duration(seconds: 1)); // Simulate API delay
      return true;
    } catch (e) {
      print('Password reset error: $e');
      return false;
    }
  }

  // Verify password (for security actions like delete account, clear data)
  static Future<bool> verifyPassword(String password) async {
    try {
      // TODO: Replace with actual API call to verify password
      // For now, simulate password verification
      await Future.delayed(Duration(milliseconds: 500)); // Simulate API delay
      
      // Mock password verification - in real app, this would check against stored password
      // For demo purposes, we'll accept any non-empty password
      return password.isNotEmpty;
    } catch (e) {
      print('Password verification error: $e');
      return false;
    }
  }
}
