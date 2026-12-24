import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_models.dart';

void main() {
  group('DiscoveryState.fromWire', () {
    test('maps known wire states accurately', () {
      expect(DiscoveryState.fromWire('active'), DiscoveryState.active);
      expect(DiscoveryState.fromWire('paused'), DiscoveryState.paused);
      expect(
        DiscoveryState.fromWire('unsupported'),
        DiscoveryState.unsupported,
      );
      expect(DiscoveryState.fromWire('idle'), DiscoveryState.idle);
      expect(DiscoveryState.fromWire(null), DiscoveryState.idle);
      expect(DiscoveryState.fromWire('unknown'), DiscoveryState.idle);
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
  });
}
