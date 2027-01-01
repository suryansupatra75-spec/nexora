import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/offline_bundle.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final files = <String, Uint8List>{};
  setUp(() {
    files.clear();
    messenger.setMockMethodCallHandler(OfflineVault.channel, (call) async {
      final args = call.arguments as Map;
      if (call.method == 'read') return files[args['key']];
      if (call.method == 'write') {
        files[args['key'] as String] = args['bytes'] as Uint8List;
      }
      if (call.method == 'deletePrefix') {
        files.removeWhere((key, _) => key.startsWith(args['prefix'] as String));
      }
      if (call.method == 'thumbnail') return args['bytes'];
      return true;
    });
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(OfflineVault.channel, null),
  );
  const p = UserProfile(
    id: 'alice',
    displayName: 'Alice',
    bio: 'hidden',
    showBio: false,
    skills: ['Flutter'],
    avatarUrl: '/private/picture',
    galleryPaths: ['/private/gallery'],
    experienceSummary: 'secret',
    showExperience: false,
  );
  test('Bluetooth export only includes visible details', () async {
    final raw = await OfflineBundle.create(p, includePosts: false);
    for (final secret in ['hidden', '/private/', 'secret']) {
      expect(utf8.decode(raw), isNot(contains(secret)));
    }
    expect(OfflineBundle.decode(raw).profile.skills, ['Flutter']);
    await expectLater(
      OfflineBundle.create(p.copyWith(isPublic: false), includePosts: false),
      throwsFormatException,
    );
  });
  test(
      'Photo attachments require consent, expire, and stay in the correct account',
      () async {
    final key = '${OfflineVault.prefix(p.id, p.id)}posts';
    final img = base64Encode([255, 216, 255, 217]);
    files[key] = OfflineVault.encode({
      'saved': DateTime.now().millisecondsSinceEpoch,
      'images': {for (var i = 0; i < 7; i++) 'id$i': img},
    });
    expect(
      OfflineBundle.decode(await OfflineBundle.create(p, includePosts: false))
          .photos,
      isEmpty,
    );
    final packet =
        OfflineBundle.decode(await OfflineBundle.create(p, includePosts: true));
    expect(packet.photos.length, 3);
    await OfflineBundle.save('bob', 'alice', packet);
    expect((await OfflineBundle.load('bob', 'alice'))?.photos.length, 3);
    expect(await OfflineBundle.load('eve', 'alice'), isNull);
    final version = OfflineVault.generation;
    final prefix = OfflineVault.prefix('bob', 'alice');
    await OfflineVault.purge(prefix);
    expect(await OfflineBundle.load('bob', 'alice'), isNull);
    expect(
      await OfflineVault.write('${prefix}direct', Uint8List(1), version),
      isFalse,
    );
    files[key] = OfflineVault.encode({
      'saved': 0,
      'images': {'x': img},
    });
    expect(
      OfflineBundle.decode(await OfflineBundle.create(p, includePosts: true))
          .photos,
      isEmpty,
    );
  });
  test('reject malformed or oversized payloads', () {
    expect(
      () => OfflineBundle.decode(Uint8List(OfflineBundle.maxBytes + 1)),
      throwsFormatException,
    );
    expect(
      () => OfflineBundle.decode(Uint8List.fromList([0])),
      throwsFormatException,
    );
  });
}
