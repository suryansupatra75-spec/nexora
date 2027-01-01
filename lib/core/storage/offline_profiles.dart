import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/profile/domain/user_profile.dart';
import '../ble/avatar_source.dart';
import '../config/supabase_config.dart';
import '../supabase/supabase_profile_sync.dart';
import 'offline_bundle.dart';

/// A server denial invalidates all cached media. A timeout only marks it stale.
class OfflineProfiles {
  OfflineProfiles(this.viewer, this.author);
  final String viewer, author;
  String get prefix => OfflineVault.prefix(viewer, author);
  static String get account => SupabaseConfig.isInitialized
      ? Supabase.instance.client.auth.currentUser?.id ?? ''
      : '';
  bool get valid =>
      isValidUuid(viewer) && isValidUuid(author) && viewer == account;
  SupabaseClient get client => Supabase.instance.client;
  static const wait = Duration(seconds: 8);

  Future<int?> access() async {
    if (!valid) throw StateError('Account changed');
    if (viewer == author) return 0;
    final count = await client
        .rpc('connection_total', params: {'target': author}).timeout(wait);
    if (!valid) throw StateError('Account changed');
    if (count is int) return count;
    await OfflineVault.purge(prefix);
    return null;
  }

  Future<Map<String, dynamic>?> saved(String kind) async {
    if (!valid) return null;
    final data = await OfflineVault.json('$prefix$kind');
    return valid ? data : null;
  }

  Future<void> store(
    String kind,
    Map<String, dynamic> value,
    int version,
  ) async {
    if (!valid) return;
    await OfflineVault.write(
      '$prefix$kind',
      OfflineVault.encode({
        ...value,
        'saved': DateTime.now().millisecondsSinceEpoch,
      }),
      version,
    );
  }

  Future<Uint8List?> avatar(String? url) async {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null || !isOwnAvatarUri(uri, author, SupabaseConfig.url)) {
      return null;
    }
    try {
      final bytes = await client.storage
          .from('profile-media')
          .download('$author/${uri.pathSegments.last}')
          .timeout(wait);
      return await OfflineVault.thumbnail(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist(UserProfile profile, int count, int version) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final previous = await saved('profile');
    final data = {
      if (profile.avatarUrl != null &&
          profile.avatarUrl == previous?['source'] &&
          previous?['portrait'] is String)
        'portrait': previous!['portrait'] as String,
      'source': profile.avatarUrl,
      'profile': sharedFields(profile),
      'total': count,
      'stamp': stamp,
    };
    await store('profile', data, version);
    if (data.containsKey('portrait')) return;
    final photo = await avatar(profile.avatarUrl);
    if (photo != null && version == OfflineVault.generation) {
      final latest = await saved('profile');
      if (latest?['stamp'] == stamp) {
        await store(
          'profile',
          {...data, 'portrait': base64Encode(photo)},
          version,
        );
      }
    }
  }

  static UserProfile restore(Map<String, dynamic> data) {
    final p =
        UserProfile.fromLocalJson(data['profile'] as Map<String, dynamic>);
    final photo = data['portrait'];
    return photo is String ? p.copyWith(avatarUrl: 'snapshot:$photo') : p;
  }

  Future<void> load(
    UserProfile fallback,
    void Function(UserProfile profile, DateTime? savedAt, int? count) show,
  ) async {
    if (!valid) return;
    final version = OfflineVault.generation;
    final old = await saved('profile');
    if (old != null && version == OfflineVault.generation) {
      try {
        show(
          restore(old),
          DateTime.fromMillisecondsSinceEpoch(old['saved'] as int),
          old['total'] as int?,
        );
      } catch (_) {}
    }
    try {
      final count = await access();
      if (!valid) return;
      if (count == null) {
        show(
          UserProfile(
            id: author,
            displayName: fallback.displayName,
            isPublic: false,
          ),
          null,
          null,
        );
        return;
      }
      final remote = await SupabaseProfileSync(client: client)
          .fetchPeerProfile(
            fallback:
                UserProfile(id: author, displayName: fallback.displayName),
          )
          .timeout(wait);
      if (remote == null || !valid || version != OfflineVault.generation) {
        return;
      }
      show(remote, null, count);
      if (!remote.isPublic) {
        await OfflineVault.purge(prefix);
        return;
      }
      await _persist(remote, count, version);
    } catch (_) {
      /* A saved copy stays usable while the server is unreachable. */
    }
  }
}
