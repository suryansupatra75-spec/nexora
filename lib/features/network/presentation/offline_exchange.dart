import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/storage/offline_bundle.dart';
import '../../../core/storage/offline_profiles.dart';
import '../../../core/supabase/supabase_profile_sync.dart';
import '../../profile/domain/user_profile.dart';
import '../data/in_memory_network_repository.dart';
import '../domain/network_models.dart';

/// The OS transport checks the session code before sending either bundle.
/// The local account and peer must remain accepted for the entire operation.
class NearbyAutoSync {
  NearbyAutoSync(this.repo, this.profile, this.notice) {
    viewer = profile().id;
    _requests = repo.handshakes.listen(_begin);
    _updates = repo.changes.listen((_) {
      final peer = _active;
      if (peer != null && !_allowed(peer)) cancel();
    });
    unawaited(_warmPosts());
  }
  static const _channel = MethodChannel('com.nexora.app/exchange');
  static const _ble = MethodChannel('com.nexora.app/ble');
  static final revision = ValueNotifier<int>(0);
  static String viewer = '';
  final InMemoryNetworkRepository repo;
  final UserProfile Function() profile;
  final ValueChanged<String> notice;
  late final StreamSubscription<ConnectionMember> _requests;
  late final StreamSubscription<void> _updates;
  ConnectionMember? _active;
  bool _disposed = false;
  int _epoch = 0;
  static final _valid = RegExp(r'^[0-9a-f]{16}$');

  bool _allowed(ConnectionMember peer) {
    final current = repo.memberById(peer.id);
    return !_disposed &&
        current != null &&
        current.status == ConnectionStatus.accepted &&
        current.ephemeralId == peer.ephemeralId &&
        _valid.hasMatch(peer.ephemeralId) &&
        !repo.blockedUserIds.contains(peer.id) &&
        profile().isPublic &&
        profile().id == viewer &&
        viewer.isNotEmpty &&
        viewer != peer.id;
  }

  // Prime the sender's published thumbnails even when Profile hasn't been opened.
  Future<void> _warmPosts() async {
    final shelf = OfflineProfiles(viewer, viewer);
    if (!shelf.valid) return;
    final version = OfflineVault.generation;
    try {
      final old = await shelf.saved('posts');
      if (old != null) return;
      final bucket = shelf.client.storage.from('profile-posts');
      final files = await bucket
          .list(
            path: shelf.author,
            searchOptions: const SearchOptions(
              limit: 3,
              sortBy: SortBy(column: 'created_at', order: 'desc'),
            ),
          )
          .timeout(OfflineProfiles.wait);
      final images = <String, String>{};
      for (final file in files) {
        if (_disposed || !shelf.valid || version != OfflineVault.generation) {
          return;
        }
        if (!RegExp(r'^[a-f0-9-]{36}\.(jpg|png|webp)$').hasMatch(file.name)) {
          continue;
        }
        final path = '${shelf.author}/${file.name}';
        final raw = await bucket.download(path).timeout(OfflineProfiles.wait);
        final small = await OfflineVault.thumbnail(raw);
        if (small != null) images[path] = base64Encode(small);
      }
      final current = await shelf.saved('posts');
      if (!_disposed && current == null) {
        await shelf.store(
          'posts',
          {'images': images, 'posts': []},
          version,
        );
      }
    } catch (_) {/* Offline startup uses the previous encrypted copy. */}
  }

  Future<void> _begin(ConnectionMember peer) async {
    if (!_allowed(peer)) return;
    if (_active != null) {
      notice('Another handshake is still syncing.');
      return;
    }
    final attempt = ++_epoch;
    _active = peer;
    bool current() => attempt == _epoch && _allowed(peer);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!current()) return;
      final avatar = await _ble.invokeMethod<Uint8List>('autoSyncAvatar');
      if (!current()) return;
      final bytes = await OfflineBundle.create(
        profile(),
        includePosts: true,
        avatar: avatar,
      );
      if (!current()) return;
      final received = await _channel.invokeMethod<Uint8List>(
        'sync',
        {'peer': peer.ephemeralId, 'name': peer.displayName, 'bytes': bytes},
      );
      if (!current() || received == null) return;
      final bundle = OfflineBundle.decode(received);
      final other = bundle.profile;
      final matches = isValidUuid(peer.id)
          ? other.id.toLowerCase() == peer.id.toLowerCase()
          : peer.handle.isNotEmpty
              ? other.effectiveHandle ==
                  peer.handle.toLowerCase().replaceFirst('@', '')
              : other.displayName.trim() == peer.displayName.trim();
      if (!matches || other.id == viewer) throw const FormatException();
      await OfflineBundle.save(viewer, peer.id, bundle);
      if (!current()) return;
      revision.value++;
      notice(
        'Synced with ${peer.displayName} · ${bundle.photos.length} photo posts',
      );
    } on PlatformException catch (e) {
      if (!current()) return;
      notice(
        switch (e.code) {
          'cancelled' => 'Nearby sync cancelled. Your connection is saved.',
          'permission' => 'Allow Nearby devices or location access to sync.',
          _ => 'Nearby sync unavailable. Your connection is saved.',
        },
      );
    } catch (_) {
      if (current()) notice('Could not verify or save this nearby card.');
    } finally {
      if (_epoch == attempt) _active = null;
    }
  }

  void cancel() {
    _epoch++;
    if (_active == null) return;
    _active = null;
    unawaited(_stop());
  }

  Future<void> _stop() async {
    try {
      await _channel.invokeMethod<bool>('cancel');
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    cancel();
    _requests.cancel();
    _updates.cancel();
    if (viewer == profile().id) viewer = '';
  }
}
