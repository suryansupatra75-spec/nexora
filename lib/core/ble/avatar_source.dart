import 'dart:io';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../config/supabase_config.dart';

/// Only download the signed-in user's own public storage object. Peer-provided
/// paths and redirects must never be relayed into the advertising pipeline.
bool isOwnAvatarUri(Uri uri, String owner, String endpoint) {
  final base = Uri.tryParse(endpoint);
  if (owner.isEmpty ||
      base == null ||
      base.scheme != 'https' ||
      base.host.isEmpty ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.host != base.host ||
      uri.port != base.port) return false;
  final prefix = '/storage/v1/object/public/profile-media/$owner/';
  return const ['avatar.jpg', 'avatar.png', 'avatar.webp']
      .any((file) => uri.path == '$prefix$file');
}

/// Android's private cache can be evicted. Never substitute a cache file
/// belonging to a different account or an older version of the same photo.
File? cachedAvatarFile(
  String source,
  String owner,
  String endpoint, {
  Directory? directory,
}) {
  final uri = Uri.tryParse(source);
  if (uri == null || !isOwnAvatarUri(uri, owner, endpoint)) return null;
  const uuid = Uuid();
  const ns = '6ba7b811-9dad-11d1-80b4-00c04fd430c8';
  final folder = uuid.v5(ns, owner);
  final key = uuid.v5(folder, source);
  return File(
    '${(directory ?? Directory.systemTemp).path}/nexora-avatar-$folder/$key',
  );
}

class AvatarSource {
  AvatarSource({
    this.endpoint = SupabaseConfig.url,
    this.directory,
  });

  final String endpoint;
  final Directory? directory;
  String? _url;
  String? _path;
  int _version = 0;

  Map<String, String> get cache => {
        if (_url != null && _path != null) 'avatarSourceUrl': _url!,
        if (_url != null && _path != null) 'avatarSourcePath': _path!,
      };

  void remember(String url, String path) {
    _url = url;
    _path = path;
  }

  Future<void> prepare(
    String? source,
    String owner,
    Future<void> Function(String?) send,
  ) async {
    final version = ++_version;
    if (source == null || !source.startsWith('https://')) {
      await send(source);
      return;
    }
    final cached =
        cachedAvatarFile(source, owner, endpoint, directory: directory);
    if (cached == null) {
      await send(null);
      return;
    }
    final uri = Uri.parse(source);
    final local = _path;
    if (_url == source && local != null && await File(local).exists()) {
      if (version == _version) await send(local);
      return;
    }
    if (await cached.exists() && await cached.length() > 0) {
      if (version == _version) {
        remember(source, cached.path);
        await send(cached.path);
      }
      return;
    }
    if (version != _version) return;
    await send(null);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    Directory? temp;
    try {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      final response =
          await request.close().timeout(const Duration(seconds: 5));
      const limit = 5 * 1024 * 1024;
      if (response.statusCode != 200 || response.contentLength > limit) return;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 4))) {
        if (version != _version || bytes.length + chunk.length > limit) return;
        bytes.add(chunk);
      }
      if (bytes.isEmpty || version != _version) return;
      await cached.parent.create(recursive: true);
      temp = await cached.parent.createTemp('download-');
      final file =
          await File('${temp.path}/photo').writeAsBytes(bytes.takeBytes());
      if (version != _version) return;
      await file.rename(cached.path);
      if (version != _version) return;
      remember(source, cached.path);
      await send(cached.path);
      await for (final entry in cached.parent.list(followLinks: false)) {
        if (version != _version) return;
        if (entry is File && entry.path != cached.path) await entry.delete();
      }
    } on Exception {
      // A missing thumbnail must not prevent discovery or expose an old photo.
    } finally {
      client.close(force: true);
      if (temp != null) await temp.delete(recursive: true);
    }
  }
}
