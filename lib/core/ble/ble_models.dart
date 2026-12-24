/// Discovery lifecycle states for the Living Network BLE engine.
enum DiscoveryState {
  idle,
  active,
  paused,
  unsupported,
  permissionDenied,
  bluetoothOff;

  static DiscoveryState fromWire(String? value) {
    return switch (value) {
      'active' => DiscoveryState.active,
      'paused' => DiscoveryState.paused,
      'unsupported' => DiscoveryState.unsupported,
      'permission_denied' => DiscoveryState.permissionDenied,
      'bluetooth_off' => DiscoveryState.bluetoothOff,
      _ => DiscoveryState.idle,
    };
  }
}

/// Sanitized proximity signal emitted from the native BLE layer.
/// Never carries PII (name, email, phone) or exact meter distances.
class NearbySignal {
  const NearbySignal({
    required this.ephemeralId,
    required this.seenAt,
    this.approxBand = 'nearby',
  });

  final String ephemeralId;
  final DateTime seenAt;
  final String approxBand;

  factory NearbySignal.fromMap(Map<Object?, Object?> map) {
    final id = (map['ephemeralId'] as String?)?.trim() ?? '';
    final iso = map['seenAtIso'] as String?;
    final band = (map['approxBand'] as String?)?.trim();
    return NearbySignal(
      ephemeralId: id,
      seenAt: iso != null
          ? DateTime.tryParse(iso) ?? DateTime.now()
          : DateTime.now(),
      approxBand: (band == null || band.isEmpty) ? 'nearby' : band,
    );
  }
}
