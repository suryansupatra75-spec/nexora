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

  /// Strict HTTPS-only URL validator rejecting unsafe schemes.
  static String? httpsUrl(String? value, {bool required = true}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? 'URL is required.' : null;
    }
    if (trimmed.length > 500) return 'URL must be under 500 characters.';
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty) {
      return 'Enter a valid https:// URL.';
    }
    return null;
  }

  static String? roleLabel(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > 80) return 'Keep role under 80 characters.';
    return null;
  }

  static String? experienceSummary(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > 400) return 'Keep summary under 400 characters.';
    return null;
  }

  static String? socialLabel(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Label is required.';
    if (trimmed.length > 60) return 'Keep label under 60 characters.';
    return null;
  }

  /// Validates image extension and max file size (8 MB default).
  static String? imageUpload({
    required String fileName,
    required int sizeBytes,
    int maxBytes = 8 * 1024 * 1024,
  }) {
    final lower = fileName.trim().toLowerCase();
    final allowed = lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
    if (!allowed) return 'Only JPG, PNG, or WebP images are supported.';
    if (sizeBytes <= 0) return 'Selected image file is empty.';
    if (sizeBytes > maxBytes) return 'Image must be 8 MB or smaller.';
    return null;
  }
}
