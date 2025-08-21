import 'package:flutter/material.dart';
import 'dart:async';

class PasswordFunctions {
  // Password validation helper method
  static bool isValidPassword(String password) {
    // Password must be at least 8 characters long
    if (password.length < 8) return false;
    
    // Must contain at least one letter
    if (!RegExp(r'[a-zA-Z]').hasMatch(password)) return false;
    
    // Must contain at least one number
    if (!RegExp(r'[0-9]').hasMatch(password)) return false;
    
    // Must contain at least one special character
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) return false;
    
    return true;
  }

  // Email validation helper method
  static bool isValidEmail(String email) {
    // Temporarily disabled for sandbox testing
    // final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    // return emailRegex.hasMatch(email.trim());
    return true; // Allow any email format for testing
  }

  // Get password requirements text
  static String getPasswordRequirementsText() {
    return 'Password must be at least 8 characters long and contain letters, numbers, and special characters.';
  }

  // Get email requirements text
  static String getEmailRequirementsText() {
    return 'Please enter a valid email address';
  }

  // Validate password and return error message if invalid
  static String? validatePassword(String password) {
    if (password.isEmpty) {
      return 'Please enter a password';
    }
    
    if (!isValidPassword(password)) {
      return getPasswordRequirementsText();
    }
    
    return null; // No error
  }

  // Validate email and return error message if invalid
  static String? validateEmail(String email) {
    // Temporarily disabled for sandbox testing
    if (email.isEmpty) {
      return 'Please enter your email';
    }
    
    // if (!isValidEmail(email)) {
    //   return getEmailRequirementsText();
    // }
    
    return null; // No error - allow any email format for testing
  }

  // Validate password confirmation
  static String? validatePasswordConfirmation(String password, String confirmPassword) {
    if (confirmPassword.isEmpty) {
      return 'Please confirm your password';
    }
    
    if (password != confirmPassword) {
      return 'Passwords do not match';
    }
    
    return null; // No error
  }

  // Validate name
  static String? validateName(String name) {
    if (name.trim().isEmpty) {
      return 'Please enter your full name';
    }
    
    return null; // No error
  }

  // Get password strength indicator
  static PasswordStrength getPasswordStrength(String password) {
    if (password.isEmpty) return PasswordStrength.none;
    
    int score = 0;
    
    // Length check
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    
    // Character variety checks
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) score++;
    
    if (score <= 2) return PasswordStrength.weak;
    if (score <= 4) return PasswordStrength.medium;
    if (score <= 6) return PasswordStrength.strong;
    return PasswordStrength.veryStrong;
  }

  // Get password strength color
  static Color getPasswordStrengthColor(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.none:
        return Colors.grey;
      case PasswordStrength.weak:
        return Colors.red;
      case PasswordStrength.medium:
        return Colors.orange;
      case PasswordStrength.strong:
        return Colors.yellow;
      case PasswordStrength.veryStrong:
        return Colors.green;
    }
  }

  // Get password strength text
  static String getPasswordStrengthText(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.none:
        return '';
      case PasswordStrength.weak:
        return 'Weak';
      case PasswordStrength.medium:
        return 'Medium';
      case PasswordStrength.strong:
        return 'Strong';
      case PasswordStrength.veryStrong:
        return 'Very Strong';
    }
  }

  // Generate a secure random password
  static String generateSecurePassword({
    int length = 12,
    bool includeUppercase = true,
    bool includeLowercase = true,
    bool includeNumbers = true,
    bool includeSpecialChars = true,
  }) {
    const String lowercase = 'abcdefghijklmnopqrstuvwxyz';
    const String uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const String numbers = '0123456789';
    const String special = '!@#\$%^&*(),.?":{}|<>';
    
    String chars = '';
    if (includeLowercase) chars += lowercase;
    if (includeUppercase) chars += uppercase;
    if (includeNumbers) chars += numbers;
    if (includeSpecialChars) chars += special;
    
    if (chars.isEmpty) chars = lowercase + uppercase + numbers + special;
    
    final random = DateTime.now().millisecondsSinceEpoch;
    String password = '';
    
    // Ensure at least one character from each required type
    if (includeLowercase) password += lowercase[random % lowercase.length];
    if (includeUppercase) password += uppercase[random % uppercase.length];
    if (includeNumbers) password += numbers[random % numbers.length];
    if (includeSpecialChars) password += special[random % special.length];
    
    // Fill the rest randomly
    while (password.length < length) {
      password += chars[random % chars.length];
    }
    
    // Shuffle the password
    List<String> passwordList = password.split('');
    passwordList.shuffle();
    return passwordList.join();
  }

  // Flash an error flag for a limited duration (e.g., to highlight a field border in red)
  // Pass a setter that updates the UI state (e.g., via setState / setDialogState)
  static void flashErrorFlag({
    required void Function(bool) setFlag,
    Duration duration = const Duration(seconds: 5),
  }) {
    try {
      setFlag(true);
      Timer(duration, () {
        try {
          setFlag(false);
        } catch (_) {
          // Dialog may have been closed; ignore set after dispose errors
        }
      });
    } catch (_) {
      // Ignore if UI context is no longer valid
    }
  }
}

// Password strength enum
enum PasswordStrength {
  none,
  weak,
  medium,
  strong,
  veryStrong,
}
