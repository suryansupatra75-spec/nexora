import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/offline_bundle.dart';
import 'package:nexora/core/storage/offline_profiles.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

class _Shelf extends OfflineProfiles {
  _Shelf(this.denied) : super('viewer', 'author');

  final bool denied;

  @override
  bool get valid => true;

  @override
  Future<int?> access() async {
    if (!denied) throw const SocketException('Offline');
    await OfflineVault.purge(prefix);
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const member = UserProfile(id: 'author', displayName: 'Sam');
  for (final denied in [true, false]) {
    test('Saved profile after access denial = $denied', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var cleared = false;
      messenger.setMockMethodCallHandler(OfflineVault.channel, (call) async {
        if (call.method == 'deletePrefix') {
          cleared = true;
          return true;
        }
        return OfflineVault.encode({
          'saved': DateTime.now().millisecondsSinceEpoch,
          'profile': sharedFields(member.copyWith(skills: ['Design'])),
          'total': 9,
        });
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(OfflineVault.channel, null),
      );
      final profiles = <UserProfile>[];
      await _Shelf(denied).load(member, (profile, saved, total) {
        profiles.add(profile);
        if (saved != null) expect(total, 9);
      });
      expect(profiles.first.skills, ['Design']);
      expect(profiles.last.isPublic, !denied);
      expect(cleared, denied);
      if (denied) expect(profiles.last.skills, isEmpty);
    });
  }
}
