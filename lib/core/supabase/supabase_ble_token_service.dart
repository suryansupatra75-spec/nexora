import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Minimal public profile returned by the `ble-ephemeral-token` Edge Function.
class ResolvedBleProfile {
  const ResolvedBleProfile({
    required this.id,
    required this.displayName,
    required this.headline,
    required this.interests,
    required this.showApproxPresence,
  });

  final String id;
  final String displayName;
  final String headline;
  final List<String> interests;
  final bool showApproxPresence;

  factory ResolvedBleProfile.fromMap(Map<String, dynamic> map) {
    final rawInterests = map['interests'];
    return ResolvedBleProfile(
      id: (map['id'] as String?) ?? '',
      displayName: (map['display_name'] as String?) ?? 'NEXORA Member',
      headline: (map['headline'] as String?) ?? '',
      interests: rawInterests is List
          ? rawInterests.whereType<String>().toList(growable: false)
          : const <String>[],
      showApproxPresence: (map['show_approx_presence'] as bool?) ?? true,
    );
  }
}

/// Calls the server-side `ble-ephemeral-token` Edge Function.
///
/// Direct table writes to `ble_ephemeral_tokens` are blocked by RLS.
class SupabaseBleTokenService {
  SupabaseBleTokenService({required this.client});

  final SupabaseClient client;

  /// Requests a fresh 15-minute rotating 16-hex-char ephemeral BLE ID.
  /// Returns `null` when offline or unauthenticated so caller can fall back.
  Future<String?> issueEphemeralId() async {
    try {
      final response = await client.functions.invoke(
        'ble-ephemeral-token',
        body: const <String, dynamic>{'action': 'issue'},
      );
      if (response.status < 200 || response.status >= 300) return null;
      final data = response.data;
      if (data is Map) {
        final id = data['ephemeralId'];
        if (id is String && RegExp(r'^[0-9a-f]{16}$').hasMatch(id)) {
          return id;
        }
      }
      return null;
    } catch (error) {
      debugPrint('Supabase issueEphemeralId failed: $error');
      return null;
    }
  }

  /// Resolves scanned 16-hex-char ephemeral IDs to minimal public profiles.
  Future<List<ResolvedBleProfile>> resolveTokens(List<String> tokens) async {
    final clean = tokens
        .map((t) => t.trim().toLowerCase())
        .where((t) => RegExp(r'^[0-9a-f]{16}$').hasMatch(t))
        .toSet()
        .take(25)
        .toList(growable: false);
    if (clean.isEmpty) return const <ResolvedBleProfile>[];
    try {
      final response = await client.functions.invoke(
        'ble-ephemeral-token',
        body: <String, dynamic>{
          'action': 'resolve',
          'tokens': clean,
        },
      );
      if (response.status < 200 || response.status >= 300) {
        return const <ResolvedBleProfile>[];
      }
      final data = response.data;
      if (data is Map && data['profiles'] is List) {
        return (data['profiles'] as List)
            .whereType<Map>()
            .map(
              (row) => ResolvedBleProfile.fromMap(
                row.cast<String, dynamic>(),
              ),
            )
            .where((p) => p.id.isNotEmpty)
            .toList(growable: false);
      }
      return const <ResolvedBleProfile>[];
    } catch (error) {
      debugPrint('Supabase resolveTokens failed: $error');
      return const <ResolvedBleProfile>[];
    }
  }
}
