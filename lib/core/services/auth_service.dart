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
      // TODO: Replace with actual API call to backend (Firebase, etc.)
      // For now, simulate a successful login with email-based user data
      await Future.delayed(Duration(seconds: 1)); // Simulate API delay
      
      // Try to get user data from backend first
      Map<String, dynamic>? backendUserData = await _getUserFromBackend(email);
      
      Map<String, dynamic> userData;
      
      if (backendUserData != null) {
        // User exists in backend, use their data
        userData = backendUserData;
        userData['lastLogin'] = DateTime.now().toIso8601String();
        
        // Update last login in backend
        await _updateUserInBackend(email, userData);
      } else {
        // User doesn't exist in backend, create new user data
        // Extract name from email (for demo purposes)
        // In real implementation, this would come from backend user profile
        String userName = _extractNameFromEmail(email);
        
        userData = {
          "id": DateTime.now().millisecondsSinceEpoch, // Unique ID for demo
          "name": userName,
          "email": email,
          "avatar": "default", // Start with default avatar
          "accountStatus": "Premium Member",
          "lastBackup": DateTime.now().toIso8601String(),
          "appVersion": "2.1.3",
          "createdAt": DateTime.now().toIso8601String(),
          "lastLogin": DateTime.now().toIso8601String(),
        };
        
        // Create user in backend
        await _createUserInBackend(userData);
      }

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

  // Helper method to extract name from email (for demo purposes)
  // In real implementation, this would come from backend user profile
  static String _extractNameFromEmail(String email) {
    try {
      // Extract the part before @ symbol
      String emailPrefix = email.split('@')[0];
      
      // Convert to title case and replace common separators
      String name = emailPrefix
          .replaceAll(RegExp(r'[._-]'), ' ') // Replace dots, underscores, hyphens with spaces
          .split(' ')
          .map((word) => word.isNotEmpty ? word[0].toUpperCase() + word.substring(1).toLowerCase() : '')
          .where((word) => word.isNotEmpty)
          .join(' ');
      
      // If name is empty or too short, use a default
      if (name.isEmpty || name.length < 2) {
        name = 'User';
      }
      
      return name;
    } catch (e) {
      print('Error extracting name from email: $e');
      return 'User';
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
      // TODO: Replace with actual API call to backend (Firebase, etc.)
      await Future.delayed(Duration(seconds: 1)); // Simulate API delay
      return true;
    } catch (e) {
      print('Password reset error: $e');
      return false;
    }
  }

  // TODO: Future backend integration methods
  // These methods will replace the current mock implementations
  
  // Future Firebase integration method
  static Future<Map<String, dynamic>?> _getUserFromBackend(String email) async {
    // TODO: Replace with actual Firebase/backend call
    // Example Firebase implementation:
    // try {
    //   final userDoc = await FirebaseFirestore.instance
    //       .collection('users')
    //       .doc(email)
    //       .get();
    //   
    //   if (userDoc.exists) {
    //     return userDoc.data() as Map<String, dynamic>;
    //   }
    //   return null;
    // } catch (e) {
    //   print('Error fetching user from backend: $e');
    //   return null;
    // }
    
    // For now, return null to use email-based name extraction
    return null;
  }

  // Future method to create user in backend
  static Future<bool> _createUserInBackend(Map<String, dynamic> userData) async {
    // TODO: Replace with actual Firebase/backend call
    // Example Firebase implementation:
    // try {
    //   await FirebaseFirestore.instance
    //       .collection('users')
    //       .doc(userData['email'])
    //       .set(userData);
    //   return true;
    // } catch (e) {
    //   print('Error creating user in backend: $e');
    //   return false;
    // }
    
    // For now, return true to simulate success
    return true;
  }

  // Future method to update user in backend
  static Future<bool> _updateUserInBackend(String email, Map<String, dynamic> userData) async {
    // TODO: Replace with actual Firebase/backend call
    // Example Firebase implementation:
    // try {
    //   await FirebaseFirestore.instance
    //       .collection('users')
    //       .doc(email)
    //       .update(userData);
    //   return true;
    // } catch (e) {
    //   print('Error updating user in backend: $e');
    //   return false;
    // }
    
    // For now, return true to simulate success
    return true;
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
