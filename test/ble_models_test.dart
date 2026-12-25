import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/ble/ble_service.dart';

void main() {
  group('DiscoveryState.fromWire', () {
    test('maps known wire states accurately', () {
      expect(DiscoveryState.fromWire('active'), DiscoveryState.active);
      expect(DiscoveryState.fromWire('paused'), DiscoveryState.paused);
      expect(
        DiscoveryState.fromWire('unsupported'),
        DiscoveryState.unsupported,
      );
      expect(
        DiscoveryState.fromWire('permission_denied'),
        DiscoveryState.permissionDenied,
      );
      expect(
        DiscoveryState.fromWire('bluetooth_off'),
        DiscoveryState.bluetoothOff,
      );
      expect(DiscoveryState.fromWire('idle'), DiscoveryState.idle);
      expect(DiscoveryState.fromWire(null), DiscoveryState.idle);
      expect(DiscoveryState.fromWire('unknown'), DiscoveryState.idle);
    });
  });

  group('generateRotatingHexToken', () {
    test('generates 16 lowercase hex chars', () {
      final token = generateRotatingHexToken();
      expect(token.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(token), isTrue);
    });
  });

  group('NearbySignal.fromMap', () {
    test('parses valid sanitized proximity payload', () {
      final signal = NearbySignal.fromMap({
        'ephemeralId': 'temp-abc-123',
        'seenAtIso': '2026-12-24T10:00:00Z',
        'approxBand': 'nearby',
      });

      expect(signal.ephemeralId, 'temp-abc-123');
      expect(signal.approxBand, 'nearby');
      expect(signal.seenAt.toUtc(), DateTime.utc(2026, 12, 24, 10));
    });

    test('defaults approxBand to nearby when missing', () {
      final signal = NearbySignal.fromMap({'ephemeralId': 'temp-xyz'});
      expect(signal.approxBand, 'nearby');
    });

    test('merges optional public preview fields cleanly', () {
      final base = NearbySignal.fromMap({'ephemeralId': 'aabbccdd11223344'});
      expect(base.hasPreview, isFalse);

      final enriched = base.mergeWith(
        NearbySignal.fromMap({
          'ephemeralId': 'aabbccdd11223344',
          'displayName': 'Elena Vance',
          'headline': 'UI Designer',
          'bio': 'Building humane spatial software.',
          'roleLabel': 'Designer',
          'statusLabel': 'Active',
          'availabilityTag': 'Open to collab',
          'handle': 'elena_vance',
          'skills': ['Figma', 'Flutter'],
          'interests': ['Design', 'AI'],
        }),
      );
      expect(enriched.hasPreview, isTrue);
      expect(enriched.displayName, 'Elena Vance');
      expect(enriched.headline, 'UI Designer');
      expect(enriched.bio, 'Building humane spatial software.');
      expect(enriched.roleLabel, 'Designer');
      expect(enriched.statusLabel, 'Active');
      expect(enriched.availabilityTag, 'Open to collab');
      expect(enriched.handle, 'elena_vance');
      expect(enriched.skills, ['Figma', 'Flutter']);
      expect(enriched.interests, ['Design', 'AI']);
      expect(enriched.toJson()['displayName'], 'Elena Vance');
      expect(enriched.toJson()['bio'], 'Building humane spatial software.');
      expect(enriched.toJson()['interests'], ['Design', 'AI']);
    });

    test('detects richer preview update including avatarPath', () {
      final nameOnly = NearbySignal(
        ephemeralId: 'aabbccdd11223344',
        seenAt: DateTime.utc(2026, 12, 25, 9),
        displayName: 'sonam',
      );
      final richer = nameOnly.mergeWith(
        NearbySignal.fromMap({
          'ephemeralId': 'aabbccdd11223344',
          'displayName': 'sonam',
          'headline': 'Flutter Dev',
          'avatarPath': '/data/peer_avatars/aabbccdd11223344.jpg',
        }),
      );
      expect(richer.isRicherOrUpdatedComparedTo(nameOnly), isTrue);
      expect(richer.avatarPath, '/data/peer_avatars/aabbccdd11223344.jpg');
    });

    test('PeerConnectionAction.fromMap parses incoming action payload', () {
      final action = PeerConnectionAction.fromMap({
        'type': 'req',
        'senderEphemeralId': '1122334455667788',
        'displayName': 'Sonam',
        'headline': 'Mobile Engineer',
        'handle': 'sonam',
      });
      expect(action.type, 'req');
      expect(action.senderEphemeralId, '1122334455667788');
      expect(action.displayName, 'Sonam');
    });
  });
}
