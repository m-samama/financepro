import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart';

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
      // Attempt Firebase login
      try {
        final cred = await fb_auth.FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
        final uid = cred.user!.uid;
        // Ensure user profile exists in Firestore
        final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);
        final snap = await userDoc.get();
        if (!snap.exists) {
          final name = _extractNameFromEmail(email);
          await userDoc.set({
            'name': name,
            'email': email,
            'avatar': 'default',
            'accountStatus': 'Standard Member',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          await userDoc.update({'updatedAt': FieldValue.serverTimestamp()});
        }

        final data = (await userDoc.get()).data() ?? {};
        final userData = {
          'id': uid,
          'name': data['name'] ?? _extractNameFromEmail(email),
          'email': data['email'] ?? email,
          'avatar': data['avatar'] ?? 'default',
          'accountStatus': data['accountStatus'] ?? 'Standard Member',
          'lastBackup': 'Never',
          'appVersion': '2.1.3',
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        final token = await cred.user!.getIdToken();
        if (token != null) {
          await prefs.setString(_authTokenKey, token);
        }
        return true;
      } catch (e) {
        // If Firebase not configured or fails, fallback to local mock (development only)
        // Remove this block after full Firebase rollout
        String userName = _extractNameFromEmail(email);
        final userData = {
          "id": DateTime.now().millisecondsSinceEpoch,
          "name": userName,
          "email": email,
          "avatar": "default",
          "accountStatus": "Standard Member",
          "lastBackup": "Never",
          "appVersion": "2.1.3",
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        await prefs.setString(_authTokenKey, 'dev_fallback_${DateTime.now().millisecondsSinceEpoch}');
        return true;
      }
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
      try {
        await fb_auth.FirebaseAuth.instance.signOut();
      } catch (_) {}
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
      // Also update Firestore if Firebase is available
      try {
        final uid = updatedUserData['id'];
        if (uid != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .set({
            'name': updatedUserData['name'],
            'email': updatedUserData['email'],
            'avatar': updatedUserData['avatar'],
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } catch (_) {}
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
      try {
        final cred = await fb_auth.FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        final uid = cred.user!.uid;
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'name': name,
          'email': email,
          'avatar': 'default',
          'accountStatus': 'Standard Member',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        final userData = {
          'id': uid,
          'name': name,
          'email': email,
          'avatar': 'default',
          'accountStatus': 'Standard Member',
          'lastBackup': 'Never',
          'appVersion': '2.1.3',
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        final token = await cred.user!.getIdToken();
        if (token != null) {
          await prefs.setString(_authTokenKey, token);
        }
        return true;
      } catch (e) {
        // Fallback dev-only
        final userData = {
          "id": DateTime.now().millisecondsSinceEpoch,
          "name": name,
          "email": email,
          "avatar": "default",
          "accountStatus": "Standard Member",
          "lastBackup": "Never",
          "appVersion": "2.1.3"
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        await prefs.setString(_authTokenKey, 'dev_fallback_${DateTime.now().millisecondsSinceEpoch}');
        return true;
      }
    } catch (e) {
      print('Registration error: $e');
      return false;
    }
  }

  // Change password
  static Future<bool> changePassword(String currentPassword, String newPassword) async {
    try {
      try {
        final user = fb_auth.FirebaseAuth.instance.currentUser;
        if (user == null) return false;
        // Re-authentication flow should be done in UI before calling this
        await user.updatePassword(newPassword);
        return true;
      } catch (e) {
        return false;
      }
    } catch (e) {
      print('Password change error: $e');
      return false;
    }
  }

  // Enhanced reset password with detailed error information
  static Future<Map<String, dynamic>> resetPassword(String email) async {
    try {
      // Email validation
      if (!_isValidEmail(email)) {
        return {
          'success': false,
          'error': 'Invalid email format',
          'errorCode': 'INVALID_EMAIL',
          'message': 'Please enter a valid email address'
        };
      }

      try {
        await fb_auth.FirebaseAuth.instance.sendPasswordResetEmail(email: email);
        return {
          'success': true,
          'message': 'Password reset email sent successfully',
          'email': email
        };
      } catch (e) {
        return _handleFirebaseAuthError(e, 'password reset');
      }
    } catch (e) {
      print('Password reset error: $e');
      return {
        'success': false,
        'error': 'Unknown error',
        'errorCode': 'UNKNOWN_ERROR',
        'message': 'An unexpected error occurred. Please try again.'
      };
    }
  }

  // Simple reset password method (original boolean return type)
  static Future<bool> resetPasswordSimple(String email) async {
    final result = await resetPassword(email);
    return result['success'] as bool;
  }

  // Email validation helper
  static bool _isValidEmail(String email) {
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    return emailRegex.hasMatch(email.trim());
  }

  // Firebase Auth error handler
  static Map<String, dynamic> _handleFirebaseAuthError(dynamic error, String operation) {
    String errorCode = 'UNKNOWN_ERROR';
    String message = 'An error occurred during $operation. Please try again.';

    if (error is fb_auth.FirebaseAuthException) {
      errorCode = error.code;
      
      switch (error.code) {
        case 'user-not-found':
          message = 'No account found with this email address. Please check your email or create a new account.';
          break;
        case 'invalid-email':
          message = 'The email address is not valid. Please enter a correct email address.';
          break;
        case 'too-many-requests':
          message = 'Too many password reset attempts. Please wait a few minutes before trying again.';
          break;
        case 'network-request-failed':
          message = 'Network error. Please check your internet connection and try again.';
          break;
        case 'operation-not-allowed':
          message = 'Password reset is not enabled for this app. Please contact support.';
          break;
        case 'user-disabled':
          message = 'This account has been disabled. Please contact support for assistance.';
          break;
        default:
          message = 'An error occurred during $operation: ${error.message}';
      }
    }

    return {
      'success': false,
      'error': error.toString(),
      'errorCode': errorCode,
      'message': message
    };
  }

  // Debug Firebase configuration
  static Future<Map<String, dynamic>> debugFirebaseConfig() async {
    try {
      final auth = fb_auth.FirebaseAuth.instance;
      final currentUser = auth.currentUser;
      
      return {
        'success': true,
        'firebaseInitialized': true,
        'currentUser': currentUser?.email ?? 'No user logged in',
        'authProviders': auth.currentUser?.providerData.map((p) => p.providerId).toList() ?? [],
        'timestamp': DateTime.now().toIso8601String(),
        'config': {
          'appName': 'Prosper Pro',
          'projectId': 'finance-tracker-pro1',
          'authEnabled': true
        }
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'firebaseInitialized': false,
        'message': 'Firebase configuration error: $e'
      };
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
      final user = fb_auth.FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) return false;
      final cred = fb_auth.EmailAuthProvider.credential(
        email: user.email!, password: password,
      );
      await user.reauthenticateWithCredential(cred);
      return true;
    } catch (e) {
      print('Password verification error: $e');
      return false;
    }
  }
}
