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
/// Optional public preview fields come only from opt-in read-only GATT reads.
/// Never carries email, phone, permanent user IDs, or exact meter distances.
class NearbySignal {
  const NearbySignal({
    required this.ephemeralId,
    required this.seenAt,
    this.approxBand = 'nearby',
    this.displayName = '',
    this.headline = '',
    this.skills = const [],
  });

  final String ephemeralId;
  final DateTime seenAt;
  final String approxBand;
  final String displayName;
  final String headline;
  final List<String> skills;

  bool get hasPreview => displayName.trim().isNotEmpty;

  NearbySignal mergeWith(NearbySignal incoming) {
    return NearbySignal(
      ephemeralId: ephemeralId,
      seenAt: incoming.seenAt,
      approxBand: incoming.approxBand,
      displayName: incoming.displayName.isNotEmpty
          ? incoming.displayName
          : displayName,
      headline: incoming.headline.isNotEmpty ? incoming.headline : headline,
      skills: incoming.skills.isNotEmpty ? incoming.skills : skills,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ephemeralId': ephemeralId,
      'seenAtIso': seenAt.toUtc().toIso8601String(),
      'approxBand': approxBand,
      'displayName': displayName,
      'headline': headline,
      'skills': skills,
    };
  }

  factory NearbySignal.fromMap(Map<Object?, Object?> map) {
    final id = (map['ephemeralId'] as String?)?.trim() ?? '';
    final iso = map['seenAtIso'] as String?;
    final band = (map['approxBand'] as String?)?.trim();
    final name = (map['displayName'] as String?)?.trim() ?? '';
    final headline = (map['headline'] as String?)?.trim() ?? '';
    final rawSkills = map['skills'];
    final skills = <String>[];
    if (rawSkills is List) {
      for (final item in rawSkills) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) skills.add(s);
      }
    }
    return NearbySignal(
      ephemeralId: id,
      seenAt: iso != null
          ? DateTime.tryParse(iso) ?? DateTime.now()
          : DateTime.now(),
      approxBand: (band == null || band.isEmpty) ? 'nearby' : band,
      displayName: name,
      headline: headline,
      skills: skills,
    );
  }
}
