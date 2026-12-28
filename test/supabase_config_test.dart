import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/config/supabase_config.dart';
import 'package:nexora/core/supabase/supabase_ble_token_service.dart';
import 'package:nexora/core/supabase/supabase_profile_sync.dart';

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

  group('Supabase helpers', () {
    test('isValidUuid accepts UUIDs and rejects local peer IDs', () {
      expect(isValidUuid('550e8400-e29b-41d4-a716-446655440000'), isTrue);
      expect(isValidUuid('peer_alice'), isFalse);
      expect(isValidUuid(''), isFalse);
    });

    test('ResolvedBleProfile.fromMap parses valid payloads safely', () {
      final profile = ResolvedBleProfile.fromMap(<String, dynamic>{
        'id': '550e8400-e29b-41d4-a716-446655440000',
        'display_name': 'Alice',
        'headline': 'Flutter dev',
        'interests': <Object?>['Flutter', 42, 'AI'],
        'show_approx_presence': false,
      });
      expect(profile.displayName, 'Alice');
      expect(profile.headline, 'Flutter dev');
      expect(profile.interests, <String>['Flutter', 'AI']);
      expect(profile.showApproxPresence, isFalse);
    });
  });
}
