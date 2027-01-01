import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../features/profile/domain/user_profile.dart';

/// Cache keys never use a person's display name as a file name.
class OfflineVault {
  static const channel = MethodChannel('com.nexora.app/vault');
  static const ttl = Duration(days: 7);
  static int generation = 0;
  static String prefix(String viewer, String author) {
    const uuid = Uuid();
    const ns = '6ba7b811-9dad-11d1-80b4-00c04fd430c8';
    String part(String input) => uuid.v5(ns, input).replaceAll('-', '');
    if (viewer.isEmpty || author.isEmpty) {
      throw ArgumentError('Missing account');
    }
    return '${part(viewer)}_${part(author)}_';
  }

  static Future<Uint8List?> read(String key) async {
    final version = generation;
    try {
      final data = await channel.invokeMethod<Uint8List>('read', {'key': key});
      return version == generation ? data : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> write(String key, Uint8List bytes, int version) async {
    if (version != generation) return false;
    try {
      return await channel
                  .invokeMethod<bool>('write', {'key': key, 'bytes': bytes}) ==
              true &&
          generation == version;
    } catch (_) {
      return false;
    }
  }

  static Future<void> purge(String prefix) async {
    generation++;
    try {
      await channel.invokeMethod<bool>('deletePrefix', {'prefix': prefix});
    } catch (_) {}
  }

  static Future<Uint8List?> thumbnail(Uint8List bytes) async {
    try {
      return await channel
          .invokeMethod<Uint8List>('thumbnail', {'bytes': bytes});
    } catch (_) {
      return null;
    }
  }

  static Uint8List encode(Map<String, dynamic> fields) =>
      Uint8List.fromList(utf8.encode(jsonEncode(fields)));
  static Future<Map<String, dynamic>?> json(String key) async {
    try {
      final bytes = await read(key);
      if (bytes == null) return null;
      final value = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final age =
          DateTime.now().millisecondsSinceEpoch - (value['saved'] as int);
      if (age < 0 || age >= ttl.inMilliseconds) return null;
      return value;
    } catch (_) {
      return null;
    }
  }
}

/// Only explicitly visible fields. Never transfer local paths, private gallery,
/// discovery settings, connection notes, or a remote URL as an image source.
Map<String, dynamic> sharedFields(UserProfile p) {
  if (!p.isPublic) throw const FormatException('Private profile');
  final clean = UserProfile(
    id: p.id,
    displayName: p.displayName,
    handle: p.handle,
    headline: p.headline,
    roleLabel: p.roleLabel,
    statusLabel: p.statusLabel,
    avatarStyle: p.avatarStyle,
    availabilityTag: p.availabilityTag,
    bio: p.showBio ? p.bio : '',
    showBio: p.showBio,
    showExperience: p.showExperience,
    showProjects: p.showProjects,
    showSocialLinks: p.showSocialLinks,
    skills: p.skills,
    interests: p.interests,
    wantedSkills: p.wantedSkills,
    experienceSummary: p.showExperience ? p.experienceSummary : '',
    experiences: p.showExperience ? p.experiences : const [],
    education: p.showExperience ? p.education : const [],
    projects: p.publicProjects,
    socialLinks: p.publicSocialLinks,
  );
  return clean.toLocalJson()
    ..remove('discoveryEnabled')
    ..remove('autoPauseHours')
    ..remove('showApproxPresence');
}

class OfflineBundle {
  const OfflineBundle._(this.profile, this.photos, this.avatar);
  final Uint8List? avatar;
  UserProfile forPeer(String id) => profile.copyWith(
        id: id,
        avatarUrl: avatar == null ? null : 'snapshot:${base64Encode(avatar!)}',
      );
  final UserProfile profile;
  final List<Uint8List> photos;
  static const maxBytes = 1024 * 1024;
  static Future<Uint8List> create(
    UserProfile me, {
    required bool includePosts,
    Uint8List? avatar,
  }) async {
    final data = sharedFields(me);
    final photos = <String>[];
    if (includePosts) {
      final saved =
          await OfflineVault.json('${OfflineVault.prefix(me.id, me.id)}posts');
      final images = saved?['images'] as Map?;
      if (images != null) {
        photos.addAll(images.values.whereType<String>().take(3));
      }
    }
    final bytes = OfflineVault.encode({
      'version': 1,
      'profile': data,
      'photos': photos,
      if (avatar != null && avatar.isNotEmpty) 'avatar': base64Encode(avatar),
    });
    if (bytes.length > maxBytes) {
      throw const FormatException('Card is too large');
    }
    return bytes;
  }

  static OfflineBundle decode(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) throw const FormatException();
    try {
      final doc = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (doc['version'] != 1) throw const FormatException();
      final raw =
          UserProfile.fromLocalJson(doc['profile'] as Map<String, dynamic>);
      if (raw.displayName.trim().isEmpty ||
          raw.displayName.length > 120 ||
          raw.id.isEmpty ||
          raw.id.length > 128) throw const FormatException();
      final profile = UserProfile.fromLocalJson(sharedFields(raw));
      final images = doc['photos'] as List;
      if (images.length > 3) throw const FormatException();
      final photos = <Uint8List>[];
      for (final item in images) {
        final photo = base64Decode(item as String);
        if (photo.length < 4 ||
            photo.length > 180 * 1024 ||
            photo[0] != 255 ||
            photo[1] != 216) throw const FormatException();
        photos.add(photo);
      }
      final avatar =
          doc['avatar'] == null ? null : base64Decode(doc['avatar'] as String);
      if (avatar != null &&
          (avatar.length < 4 ||
              avatar.length > 180 * 1024 ||
              avatar[0] != 255 ||
              avatar[1] != 216)) throw const FormatException();
      return OfflineBundle._(profile, photos, avatar);
    } catch (_) {
      throw const FormatException('Invalid Bluetooth card');
    }
  }

  static Future<void> save(
    String viewer,
    String peerId,
    OfflineBundle bundle,
  ) async {
    final version = OfflineVault.generation;
    final images = <String>[];
    for (final photo in bundle.photos) {
      final safe = await OfflineVault.thumbnail(photo);
      if (safe == null) throw const FormatException('Invalid photo');
      images.add(base64Encode(safe));
    }
    final portrait = bundle.avatar == null
        ? null
        : await OfflineVault.thumbnail(bundle.avatar!);
    if (bundle.avatar != null && portrait == null) {
      throw const FormatException();
    }
    final bytes = OfflineVault.encode({
      if (portrait != null) 'avatar': base64Encode(portrait),
      'version': 1,
      'saved': DateTime.now().millisecondsSinceEpoch,
      'profile': sharedFields(bundle.profile),
      'photos': images,
    });
    if (bytes.length > maxBytes ||
        !await OfflineVault.write(
          '${OfflineVault.prefix(viewer, peerId)}direct',
          bytes,
          version,
        )) {
      throw StateError('Could not save offline');
    }
  }

  static Future<OfflineBundle?> load(String viewer, String peerId) async {
    if (viewer.isEmpty || peerId.isEmpty) return null;
    final doc =
        await OfflineVault.json('${OfflineVault.prefix(viewer, peerId)}direct');
    if (doc == null) return null;
    try {
      return decode(OfflineVault.encode(doc));
    } catch (_) {
      return null;
    }
  }
}
