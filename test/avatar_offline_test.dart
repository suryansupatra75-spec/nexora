import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/avatar_source.dart';

void main() {
  const endpoint = 'https://project.supabase.co';
  const photo =
      '$endpoint/storage/v1/object/public/profile-media/me/avatar.jpg?v=1';

  test('BLE reuses only the exact owner and version after an offline restart',
      () async {
    final directory = await Directory.systemTemp.createTemp('nexora-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = cachedAvatarFile(photo, 'me', endpoint, directory: directory)!;
    await file.parent.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    final source = AvatarSource(endpoint: endpoint, directory: directory);
    final sent = <String?>[];
    Future<void> send(String? path) async {
      sent.add(path);
    }

    await source.prepare(photo, 'me', send);
    expect(sent, [file.path]);
    expect(source.cache['avatarSourcePath'], file.path);
    await source.prepare(photo, 'another', send);
    expect(sent.last, isNull);
    final updated = cachedAvatarFile(
      photo.replaceAll('v=1', 'v=2'),
      'me',
      endpoint,
      directory: directory,
    );
    expect(updated!.path, isNot(file.path));
    expect(await updated.exists(), isFalse);
  });
}
