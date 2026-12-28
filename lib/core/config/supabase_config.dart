/// Runtime Supabase configuration supplied via `--dart-define`.
///
/// Never hardcode keys or embed a `service_role` key in the mobile client.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static void markInitialized({required bool value}) {
    _initialized = value;
  }

  static bool get isConfigured => validateValues(url: url, anonKey: anonKey);

  static bool validateValues({
    required String url,
    required String anonKey,
  }) {
    final trimmedUrl = url.trim();
    final trimmedKey = anonKey.trim();
    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) return false;
    final uri = Uri.tryParse(trimmedUrl);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    return uri.host.isNotEmpty;
  }
}
