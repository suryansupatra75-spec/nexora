import 'dart:math';

/// Discovery state controlled explicitly by the user (Rule 8: OFF by default).
enum DiscoveryState {
  idle('idle'),
  active('active'),
  paused('paused'),
  unsupported('unsupported'),
  permissionDenied('permission_denied'),
  bluetoothOff('bluetooth_off');

  const DiscoveryState(this.wireValue);
  final String wireValue;

  static DiscoveryState fromWire(String? raw) {
    for (final value in DiscoveryState.values) {
      if (value.wireValue == raw) return value;
    }
    return DiscoveryState.idle;
  }
}

/// Sanitized proximity event emitted by the native Android BLE bridge.
/// Never carries MAC addresses, emails, phone numbers, permanent IDs, or
/// exact meter distances.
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
    this.openFor = '',
    this.openUntil = 0,
    this.handle = '',
    this.avatarPath = '',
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
  final String openFor;
  final int openUntil;
  String openAt(DateTime now) {
    final remaining = openUntil - now.millisecondsSinceEpoch;
    return remaining > 0 && remaining <= 600000 ? openFor : '';
  }

  final String handle;
  final String avatarPath;
  final List<String> skills;
  final List<String> interests;

  bool get hasPreview => displayName.trim().isNotEmpty;

  /// True when [other] has fewer details than this signal (used to avoid
  /// skipping updates when a cached name-only card receives full BLE details).
  bool isRicherOrUpdatedComparedTo(NearbySignal other) {
    if (displayName != other.displayName) return true;
    if (headline != other.headline) return true;
    if (bio != other.bio) return true;
    if (roleLabel != other.roleLabel) return true;
    if (statusLabel != other.statusLabel) return true;
    if (openFor != other.openFor || openUntil != other.openUntil) return true;
    if (availabilityTag != other.availabilityTag) return true;
    if (handle != other.handle) return true;
    if (avatarPath != other.avatarPath) return true;
    if (skills.join('|') != other.skills.join('|')) return true;
    if (interests.join('|') != other.interests.join('|')) return true;
    return false;
  }

  NearbySignal mergeWith(NearbySignal newer) {
    // A complete card replaces the previous selection, including cleared fields.
    if (newer.hasPreview &&
        (newer.roleLabel.endsWith(' card') || roleLabel.endsWith(' card'))) {
      return NearbySignal.fromMap({
        ...newer.toJson(),
        'avatarPath': newer.avatarPath.isEmpty ? avatarPath : newer.avatarPath,
        'openFor': newer.openFor,
        'openUntil': newer.openUntil,
      });
    }
    return NearbySignal(
      openFor: newer.hasPreview ? newer.openFor : openFor,
      openUntil: newer.hasPreview ? newer.openUntil : openUntil,
      ephemeralId: ephemeralId,
      seenAt: newer.seenAt.isAfter(seenAt) ? newer.seenAt : seenAt,
      approxBand: newer.approxBand.isNotEmpty ? newer.approxBand : approxBand,
      displayName:
          newer.displayName.isNotEmpty ? newer.displayName : displayName,
      headline: newer.headline.isNotEmpty ? newer.headline : headline,
      bio: newer.bio.isNotEmpty ? newer.bio : bio,
      roleLabel: newer.roleLabel.isNotEmpty ? newer.roleLabel : roleLabel,
      statusLabel:
          newer.statusLabel.isNotEmpty ? newer.statusLabel : statusLabel,
      availabilityTag: newer.availabilityTag.isNotEmpty
          ? newer.availabilityTag
          : availabilityTag,
      handle: newer.handle.isNotEmpty ? newer.handle : handle,
      avatarPath: newer.avatarPath.isNotEmpty ? newer.avatarPath : avatarPath,
      skills: newer.skills.isNotEmpty ? newer.skills : skills,
      interests: newer.interests.isNotEmpty ? newer.interests : interests,
    );
  }

  Map<String, dynamic> toJson() => {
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
        'avatarPath': avatarPath,
        'skills': skills,
        'interests': interests,
      };

  static List<String> _parseList(Object? raw) {
    final out = <String>[];
    if (raw is List) {
      for (final item in raw) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) out.add(s);
      }
    }
    return out;
  }

  factory NearbySignal.fromMap(Map<dynamic, dynamic> map) {
    final id = (map['ephemeralId'] as String?)?.trim() ?? '';
    final iso = map['seenAtIso'] as String?;
    final band = (map['approxBand'] as String?)?.trim();
    return NearbySignal(
      ephemeralId: id,
      openFor: (map['openFor'] as String?) ?? '',
      openUntil: (map['openUntil'] as int?) ?? 0,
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
      avatarPath: (map['avatarPath'] as String?)?.trim() ?? '',
      skills: _parseList(map['skills']),
      interests: _parseList(map['interests']),
    );
  }
}

/// Opted-in BLE peer connection action (`req`, `acc`, or `dec`).
/// Never carries email, phone, password, or permanent account IDs.
class PeerConnectionAction {
  const PeerConnectionAction({
    required this.type,
    required this.senderEphemeralId,
    required this.displayName,
    this.headline = '',
    this.handle = '',
    this.avatarPath = '',
    this.body = '',
  });

  final String type;
  final String senderEphemeralId;
  final String displayName;
  final String headline;
  final String handle;
  final String avatarPath;
  final String body;

  factory PeerConnectionAction.fromMap(Map<dynamic, dynamic> map) {
    return PeerConnectionAction(
      type: (map['type'] as String?)?.trim() ?? '',
      senderEphemeralId: (map['senderEphemeralId'] as String?)?.trim() ?? '',
      displayName: (map['displayName'] as String?)?.trim() ?? '',
      headline: (map['headline'] as String?)?.trim() ?? '',
      handle: (map['handle'] as String?)?.trim() ?? '',
      avatarPath: (map['avatarPath'] as String?)?.trim() ?? '',
      body: (map['body'] as String?)?.trim() ?? '',
    );
  }
}

/// Generates a local cryptographically random 16-hex-char rotating token
/// for preview mode before Supabase Edge Function token minting is connected.
String generateRotatingHexToken() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 8; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}
