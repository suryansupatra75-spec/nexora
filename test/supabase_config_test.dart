import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/config/supabase_config.dart';

void main() {
  group('SupabaseConfig', () {
    test('isConfigured is false when dart-defines are unset', () {
      expect(SupabaseConfig.isConfigured, isFalse);
      expect(SupabaseConfig.isInitialized, isFalse);
    });

    test('validateValues accepts https URL and non-empty anon key', () {
      expect(
        SupabaseConfig.validateValues(
          url: 'https://example.supabase.co',
          anonKey: 'public-anon-key',
        ),
        isTrue,
      );
    });

    test('validateValues rejects empty, http, or malformed values', () {
      expect(
        SupabaseConfig.validateValues(url: '', anonKey: 'public-anon-key'),
        isFalse,
      );
      expect(
        SupabaseConfig.validateValues(
          url: 'https://example.supabase.co',
          anonKey: '   ',
        ),
        isFalse,
      );
      expect(
        SupabaseConfig.validateValues(
          url: 'http://example.supabase.co',
          anonKey: 'public-anon-key',
        ),
        isFalse,
      );
      expect(
        SupabaseConfig.validateValues(
          url: 'https://',
          anonKey: 'public-anon-key',
        ),
        isFalse,
      );
    });
  });
}
