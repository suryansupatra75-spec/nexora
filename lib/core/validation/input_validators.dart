/// Client-side input validators mirroring backend PostgreSQL constraints.
abstract final class InputValidators {
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email is required.';
    if (!_emailPattern.hasMatch(trimmed)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) return 'Password is required.';
    if (raw.length < 8) return 'Password must be at least 8 characters.';
    return null;
  }

  static String? displayName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Display name is required.';
    if (trimmed.length > 80) return 'Keep your name under 80 characters.';
    return null;
  }

  static String? headline(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > 120) return 'Keep your headline under 120 characters.';
    return null;
  }

  static String? bio(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > 400) return 'Keep your bio under 400 characters.';
    return null;
  }
}
