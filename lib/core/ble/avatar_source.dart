import 'dart:io';
import 'dart:typed_data';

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

class AvatarSource {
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
    final uri = Uri.tryParse(source);
    if (uri == null || !isOwnAvatarUri(uri, owner, SupabaseConfig.url)) {
      await send(null);
      return;
    }
    final local = _path;
    if (_url == source && local != null && await File(local).exists()) {
      if (version == _version) await send(local);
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
      temp = await Directory.systemTemp.createTemp('nexora-avatar-');
      final file =
          await File('${temp.path}/photo').writeAsBytes(bytes.takeBytes());
      if (version == _version) await send(file.path);
    } on Exception {
      // A missing thumbnail must not prevent discovery or expose an old photo.
    } finally {
      client.close(force: true);
      if (temp != null) await temp.delete(recursive: true);
    }
  }
}
