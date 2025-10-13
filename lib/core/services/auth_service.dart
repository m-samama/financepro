import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'user_rewards_service.dart';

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

  // Login user with enhanced backend validation
  static Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      // Attempt Firebase login
      try {
        final cred = await fb_auth.FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
        final uid = cred.user!.uid;
        
        // Validate user against Firestore backend
        print('🔄 Validating user in backend: $uid');
        final validationResult = await _validateUserInBackend(uid, email);
        print('📋 Validation result: ${validationResult}');
        
        if (!validationResult['valid']) {
          print('❌ USER VALIDATION FAILED for $uid: ${validationResult['message']}');
          // Sign out if validation fails
          await fb_auth.FirebaseAuth.instance.signOut();
          return {
            'success': false,
            'error': 'User validation failed',
            'errorCode': 'USER_INVALID',
            'message': validationResult['message'] ?? 'User account is not valid. Please contact support.'
          };
        }
        print('✅ User validation passed for: $uid');
        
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
            'lastLoginAt': FieldValue.serverTimestamp(),
            'isActive': true,
          });
        } else {
          await userDoc.update({
            'updatedAt': FieldValue.serverTimestamp(),
            'lastLoginAt': FieldValue.serverTimestamp(),
            'isActive': true,
          });
        }

        final data = (await userDoc.get()).data() ?? {};
        final userData = {
          'id': uid,
          'name': data['name'] ?? _extractNameFromEmail(email),
          'email': data['email'] ?? email,
          'avatar': data['avatar'] ?? 'default',
          'accountStatus': data['accountStatus'] ?? 'Standard Member',
          'lastBackup': 'Never',
          'appVersion': '2.2.1',
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        final token = await cred.user!.getIdToken();
        if (token != null) {
          await prefs.setString(_authTokenKey, token);
        }
        return {
          'success': true,
          'message': 'Login successful',
          'userData': userData
        };
      } catch (e) {
        // Handle Firebase Auth errors
        if (e is fb_auth.FirebaseAuthException) {
          return _handleFirebaseAuthError(e, 'login');
        }
        
        // If Firebase not configured or fails, fallback to local mock (development only)
        // Remove this block after full Firebase rollout
        print('Firebase login failed, using fallback: $e');
        String userName = _extractNameFromEmail(email);
        final userData = {
          "id": DateTime.now().millisecondsSinceEpoch,
          "name": userName,
          "email": email,
          "avatar": "default",
          "accountStatus": "Standard Member",
          "lastBackup": "Never",
          "appVersion": "2.2.1",
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        await prefs.setString(_authTokenKey, 'dev_fallback_${DateTime.now().millisecondsSinceEpoch}');
        return {
          'success': true,
          'message': 'Login successful (development mode)',
          'userData': userData
        };
      }
    } catch (e) {
      print('Login error: $e');
      return {
        'success': false,
        'error': 'Unknown error',
        'errorCode': 'UNKNOWN_ERROR',
        'message': 'An unexpected error occurred during login. Please try again.'
      };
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

  // Update user profile - returns canonical user data on success
  static Future<Map<String, dynamic>?> updateProfile(Map<String, dynamic> updatedUserData) async {
    final opId = DateTime.now().millisecondsSinceEpoch.toString();
    print('[$opId] AuthService.updateProfile START for user: ${updatedUserData['id']}');
    
    try {
      // Save to SharedPreferences first (local cache)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, json.encode(updatedUserData));
      print('[$opId] ✅ Saved to SharedPreferences');
      
      // Update Firestore (backend persistence)
      final uid = updatedUserData['id'];
      if (uid == null || uid.toString().isEmpty) {
        print('[$opId] ❌ Missing user ID, cannot persist to Firestore');
        throw Exception('User ID is required for profile update');
      }
      
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid.toString())
            .set({
          'name': updatedUserData['name'],
          'email': updatedUserData['email'],
          'avatar': updatedUserData['avatar'],
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        
        print('[$opId] ✅ Saved to Firestore');
        
        // Update profile completion achievement
        try {
          await UserRewardsService.updateProfileCompletion();
          print('[$opId] ✅ Updated profile completion achievement');
        } catch (e) {
          print('[$opId] ⚠️ Could not update profile completion achievement: $e');
        }
        
        // Return the canonical user data (what was successfully saved)
        print('[$opId] ✅ Profile update SUCCESS - returning canonical data');
        return updatedUserData;
      } catch (firestoreError) {
        print('[$opId] ❌ Firestore update failed: $firestoreError');
        // Rethrow to let caller know backend save failed
        throw Exception('Failed to save profile to server: $firestoreError');
      }
    } catch (e, st) {
      print('[$opId] ❌ Profile update error: $e\n$st');
      rethrow;
    }
  }

  // Get auth token
  static Future<String?> getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_authTokenKey);
  }

  // Register new user with enhanced backend validation
  static Future<Map<String, dynamic>> register(String name, String email, String password) async {
    try {
      // Check if user already exists in backend
      final userExists = await _userExistsInBackend(email);
      if (userExists) {
        return {
          'success': false,
          'error': 'User already exists',
          'errorCode': 'USER_EXISTS',
          'message': 'An account with this email already exists. Please try logging in instead.'
        };
      }
      
      try {
        final cred = await fb_auth.FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        final uid = cred.user!.uid;
        
        print('✅ Firebase Auth user created successfully: $uid');
        
        // Create user profile in Firestore with enhanced validation fields
        try {
          print('🔄 Attempting to create Firestore user document for: $uid');
          await FirebaseFirestore.instance.collection('users').doc(uid).set({
            'name': name,
            'email': email,
            'avatar': 'default',
            'accountStatus': 'Standard Member',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'lastLoginAt': FieldValue.serverTimestamp(),
            'isActive': true,
            'isSuspended': false,
            'isBanned': false,
            'emailVerified': false, // Will be set to true when user verifies email
            'loginAttempts': 0,
            'lastLoginAttempt': null,
          });
          print('✅ Firestore user document created successfully for: $uid');
        } catch (firestoreError) {
          print('❌ FIRESTORE CREATION FAILED for $uid: $firestoreError');
          print('❌ Error type: ${firestoreError.runtimeType}');
          print('❌ Error details: ${firestoreError.toString()}');
          
          // Don't fall back to dev mode - this should be a hard failure
          // Clean up the Firebase Auth user since Firestore failed
          await cred.user!.delete();
          print('🧹 Cleaned up Firebase Auth user due to Firestore failure');
          
          return {
            'success': false,
            'error': 'Firestore creation failed',
            'errorCode': 'FIRESTORE_ERROR',
            'message': 'Unable to create user profile. Please try again or contact support if the problem persists.',
            'debugInfo': firestoreError.toString(),
          };
        }
        
        final userData = {
          'id': uid,
          'name': name,
          'email': email,
          'avatar': 'default',
          'accountStatus': 'Standard Member',
          'lastBackup': 'Never',
          'appVersion': '2.2.1',
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        final token = await cred.user!.getIdToken();
        if (token != null) {
          await prefs.setString(_authTokenKey, token);
        }
        return {
          'success': true,
          'message': 'Account created successfully',
          'userData': userData
        };
      } catch (e) {
        // Handle Firebase Auth errors
        if (e is fb_auth.FirebaseAuthException) {
          return _handleFirebaseAuthError(e, 'registration');
        }
        
        // Fallback dev-only
        print('Firebase registration failed, using fallback: $e');
        final userData = {
          "id": DateTime.now().millisecondsSinceEpoch,
          "name": name,
          "email": email,
          "avatar": "default",
          "accountStatus": "Standard Member",
          "lastBackup": "Never",
          "appVersion": "2.2.1"
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        await prefs.setBool(_isLoggedInKey, true);
        await prefs.setString(_authTokenKey, 'dev_fallback_${DateTime.now().millisecondsSinceEpoch}');
        return {
          'success': true,
          'message': 'Account created successfully (development mode)',
          'userData': userData
        };
      }
    } catch (e) {
      print('Registration error: $e');
      return {
        'success': false,
        'error': 'Unknown error',
        'errorCode': 'UNKNOWN_ERROR',
        'message': 'An unexpected error occurred during registration. Please try again.'
      };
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

  // Check if user already exists in backend (for registration)
  static Future<bool> _userExistsInBackend(String email) async {
    try {
      // Check if user exists in Firestore by email
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      
      return querySnapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking if user exists: $e');
      return false; // Assume user doesn't exist if check fails
    }
  }

  // Validate user against backend (Firestore)
  static Future<Map<String, dynamic>> _validateUserInBackend(String uid, String email) async {
    try {
      print('🔍 Checking Firestore document for user: $uid');
      final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);
      final snap = await userDoc.get();
      
      if (!snap.exists) {
        print('📄 User document does not exist - treating as new user: $uid');
        return {
          'valid': true, // New user, allow creation
          'message': null
        };
      }
      
      print('📄 User document exists, validating: $uid');
      
      final userData = snap.data();
      if (userData == null) {
        return {
          'valid': false,
          'message': 'User data is corrupted. Please contact support.'
        };
      }
      
      // Check if user account is active
      final isActive = userData['isActive'] ?? true;
      if (!isActive) {
        return {
          'valid': false,
          'message': 'Your account has been deactivated. Please contact support.'
        };
      }
      
      // Check if user account is suspended
      final isSuspended = userData['isSuspended'] ?? false;
      if (isSuspended) {
        return {
          'valid': false,
          'message': 'Your account has been suspended. Please contact support.'
        };
      }
      
      // Check if user account is banned
      final isBanned = userData['isBanned'] ?? false;
      if (isBanned) {
        return {
          'valid': false,
          'message': 'Your account has been banned. Please contact support.'
        };
      }
      
      // Check email verification if required (temporarily disabled)
      // final emailVerified = userData['emailVerified'] ?? true;
      // if (!emailVerified) {
      //   return {
      //     'valid': false,
      //     'message': 'Please verify your email address before logging in.'
      //   };
      // }
      
      // Check account status
      final accountStatus = userData['accountStatus'] ?? 'Standard Member';
      if (accountStatus == 'Terminated') {
        return {
          'valid': false,
          'message': 'Your account has been terminated. Please contact support.'
        };
      }
      
      return {
        'valid': true,
        'message': null
      };
    } catch (e) {
      print('❌ USER VALIDATION ERROR for $uid: $e');
      print('❌ Error type: ${e.runtimeType}');
      print('❌ Error details: ${e.toString()}');
      return {
        'valid': false,
        'message': 'Unable to validate user account. Please try again.',
        'debugInfo': e.toString(),
      };
    }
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
