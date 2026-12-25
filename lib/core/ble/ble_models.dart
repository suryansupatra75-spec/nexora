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
    this.bio = '',
    this.roleLabel = '',
    this.statusLabel = '',
    this.availabilityTag = '',
    this.handle = '',
    this.skills = const [],
    this.interests = const [],
  });

  final String ephemeralId;
  final DateTime seenAt;
  final String approxBand;
  final String displayName;
  final String headline;
  final String bio;
  final String roleLabel;
  final String statusLabel;
  final String availabilityTag;
  final String handle;
  final List<String> skills;
  final List<String> interests;

  bool get hasPreview => displayName.trim().isNotEmpty;

  NearbySignal mergeWith(NearbySignal incoming) {
    String pick(String next, String prev) => next.isNotEmpty ? next : prev;
    return NearbySignal(
      ephemeralId: ephemeralId,
      seenAt: incoming.seenAt,
      approxBand: incoming.approxBand,
      displayName: pick(incoming.displayName, displayName),
      headline: pick(incoming.headline, headline),
      bio: pick(incoming.bio, bio),
      roleLabel: pick(incoming.roleLabel, roleLabel),
      statusLabel: pick(incoming.statusLabel, statusLabel),
      availabilityTag: pick(incoming.availabilityTag, availabilityTag),
      handle: pick(incoming.handle, handle),
      skills: incoming.skills.isNotEmpty ? incoming.skills : skills,
      interests: incoming.interests.isNotEmpty ? incoming.interests : interests,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ephemeralId': ephemeralId,
      'seenAtIso': seenAt.toUtc().toIso8601String(),
      'approxBand': approxBand,
      'displayName': displayName,
      'headline': headline,
      'bio': bio,
      'roleLabel': roleLabel,
      'statusLabel': statusLabel,
      'availabilityTag': availabilityTag,
      'handle': handle,
      'skills': skills,
      'interests': interests,
    };
  }

  static List<String> _parseList(Object? raw) {
    if (raw is! List) return const [];
    final out = <String>[];
    for (final item in raw) {
      final s = item?.toString().trim() ?? '';
      if (s.isNotEmpty) out.add(s);
    }
    return out;
  }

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
      displayName: (map['displayName'] as String?)?.trim() ?? '',
      headline: (map['headline'] as String?)?.trim() ?? '',
      bio: (map['bio'] as String?)?.trim() ?? '',
      roleLabel: (map['roleLabel'] as String?)?.trim() ?? '',
      statusLabel: (map['statusLabel'] as String?)?.trim() ?? '',
      availabilityTag: (map['availabilityTag'] as String?)?.trim() ?? '',
      handle: (map['handle'] as String?)?.trim() ?? '',
      skills: _parseList(map['skills']),
      interests: _parseList(map['interests']),
    );
  }
}
