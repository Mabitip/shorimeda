enum PasswordStrength {
  weak('Weak', 0.25),
  fair('Fair', 0.5),
  good('Good', 0.75),
  strong('Strong', 1.0);

  const PasswordStrength(this.label, this.progress);
  final String label;
  final double progress;
}

class PasswordStrengthReport {
  const PasswordStrengthReport({
    required this.strength,
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSpecialChar,
  });

  final PasswordStrength strength;
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSpecialChar;
}

abstract final class Validators {
  static String? requiredField(String? value, [String label = 'This field']) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required';
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(value.trim())) return 'Enter a valid email address';
    return null;
  }

  static String? ethiopianPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final cleaned = value.replaceAll(RegExp(r'[\s\-()]'), '');
    final regex = RegExp(r'^(\+251|251|0)?[79]\d{8}$');
    if (!regex.hasMatch(cleaned)) {
      return 'Enter a valid Ethiopian phone (e.g. +251911234567)';
    }
    return null;
  }

  static String? emailOrEthiopianPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email or phone number is required';
    }
    final trimmed = value.trim();
    if (trimmed.contains('@')) {
      return email(trimmed);
    }
    return ethiopianPhone(trimmed);
  }

  static PasswordStrengthReport evaluatePassword(String value) {
    final hasMinLength = value.length >= 8;
    final hasUppercase = RegExp(r'[A-Z]').hasMatch(value);
    final hasLowercase = RegExp(r'[a-z]').hasMatch(value);
    final hasDigit = RegExp(r'\d').hasMatch(value);
    final hasSpecialChar = RegExp(r'[^A-Za-z0-9]').hasMatch(value);

    var score = 0;
    if (hasMinLength) score++;
    if (hasUppercase && hasLowercase) score++;
    if (hasDigit) score++;
    if (hasSpecialChar || value.length >= 12) score++;

    final strength = switch (score) {
      <= 1 => PasswordStrength.weak,
      2 => PasswordStrength.fair,
      3 => PasswordStrength.good,
      _ => PasswordStrength.strong,
    };

    return PasswordStrengthReport(
      strength: strength,
      hasMinLength: hasMinLength,
      hasUppercase: hasUppercase,
      hasLowercase: hasLowercase,
      hasDigit: hasDigit,
      hasSpecialChar: hasSpecialChar,
    );
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 8) return 'Password must be at least 8 characters';
    return null;
  }

  static String? strongPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    final report = evaluatePassword(value);
    if (!report.hasMinLength) return 'Password must be at least 8 characters';
    if (!report.hasUppercase || !report.hasLowercase) {
      return 'Include both uppercase and lowercase letters';
    }
    if (!report.hasDigit) return 'Include at least one number';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != original) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String? otpCode(String? value, {int length = 6}) {
    if (value == null || value.trim().isEmpty) {
      return 'Verification code is required';
    }
    final cleaned = value.trim();
    if (!RegExp('^\\d{$length}\$').hasMatch(cleaned)) {
      return 'Enter the $length-digit verification code';
    }
    return null;
  }

  static String? positiveAmount(
    String? value, {
    String label = 'Amount',
    double min = 1,
    double? max,
  }) {
    if (value == null || value.trim().isEmpty) return '$label is required';
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < min) {
      return 'Enter a valid $label (minimum ${min.toStringAsFixed(0)} ETB)';
    }
    if (max != null && parsed > max) {
      return '$label cannot exceed ${max.toStringAsFixed(0)} ETB';
    }
    return null;
  }
}
