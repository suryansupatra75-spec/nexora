import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/profile/domain/user_profile.dart';
import 'profile_portfolio.dart';

const _profileFields =
    '*,social_links(*),experiences(*),education(*),projects(*)';

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool isValidUuid(String value) => _uuidPattern.hasMatch(value.trim());

/// Syncs user profiles and HD avatar/cover media with Supabase under RLS.
class SupabaseProfileSync {
  SupabaseProfileSync({required this.client});

  static const String mediaBucket = 'profile-media';
  static const int maxUploadBytes = 5 * 1024 * 1024;

  final SupabaseClient client;

  String? _pickHttps(Object? raw, String? local) {
    if (raw is String && raw.toLowerCase().startsWith('https://')) {
      return raw;
    }
    return local;
  }

  List<String> _strList(Object? raw, List<String> local) {
    if (raw is List) {
      return raw.whereType<String>().toList(growable: false);
    }
    return local;
  }

  /// Uploads a local image file to `profile-media/{userId}/{kind}.{ext}`
  /// and returns a public `https://` URL (with cache-busting timestamp).
  Future<String?> uploadProfileImage({
    required String userId,
    required String localPath,
    required String kind,
  }) async {
    final uid = userId.trim();
    final trimmed = localPath.trim();
    if (!isValidUuid(uid) || trimmed.isEmpty) return null;
    if (trimmed.toLowerCase().startsWith('https://')) return trimmed;
    final cleanPath = trimmed.replaceFirst(RegExp(r'^file://'), '');
    try {
      final file = File(cleanPath);
      if (!file.existsSync()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxUploadBytes) return null;

      final lower = cleanPath.toLowerCase();
      final String ext;
      final String mime;
      if (lower.endsWith('.png')) {
        ext = 'png';
        mime = 'image/png';
      } else if (lower.endsWith('.webp')) {
        ext = 'webp';
        mime = 'image/webp';
      } else {
        ext = 'jpg';
        mime = 'image/jpeg';
      }
      final objectPath = '$uid/$kind.$ext';

      await client.storage.from(mediaBucket).uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(contentType: mime, upsert: true),
          );
      final publicUrl =
          client.storage.from(mediaBucket).getPublicUrl(objectPath);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      return '$publicUrl?v=$stamp';
    } catch (error) {
      debugPrint('Supabase uploadProfileImage ($kind) failed: $error');
      return null;
    }
  }

  Future<UserProfile?> fetchOwnProfile(
    String userId, {
    required UserProfile fallback,
  }) async {
    final uid = userId.trim();
    if (!isValidUuid(uid)) return null;
    try {
      final query =
          client.from('profiles').select(_profileFields).eq('id', uid);
      final row = await query.maybeSingle();
      if (row == null) return null;

      final remoteName = (row['display_name'] as String?)?.trim() ?? '';
      final remoteHandle = (row['handle'] as String?)?.trim() ?? '';
      final remoteAvail = (row['availability_tag'] as String?)?.trim() ?? '';
      final remoteExp = row['experience_summary'] as String?;
      final remoteApprox = row['show_approx_presence'] as bool?;
      final remoteAutoPause = (row['auto_pause_hours'] as num?)?.toInt();

      final profile = fallback.copyWith(
        id: uid,
        displayName: remoteName.isNotEmpty ? remoteName : fallback.displayName,
        handle: remoteHandle.isNotEmpty ? remoteHandle : fallback.handle,
        availabilityTag:
            remoteAvail.isNotEmpty ? remoteAvail : fallback.availabilityTag,
        headline: (row['headline'] as String?) ?? fallback.headline,
        bio: (row['bio'] as String?) ?? fallback.bio,
        avatarStyle: row['avatar_style'] as String? ?? fallback.avatarStyle,
        avatarUrl: _pickHttps(row['avatar_url'], fallback.avatarUrl),
        clearAvatarUrl: row['avatar_url'] == null &&
            (fallback.avatarUrl?.startsWith('https://') ?? false),
        coverUrl: _pickHttps(row['cover_url'], fallback.coverUrl),
        roleLabel: (row['role_label'] as String?) ?? fallback.roleLabel,
        statusLabel: (row['status_label'] as String?) ?? fallback.statusLabel,
        experienceSummary: remoteExp ?? fallback.experienceSummary,
        skills: _strList(row['skills'], fallback.skills),
        wantedSkills: _strList(row['wanted_skills'], fallback.wantedSkills),
        interests: _strList(row['interests'], fallback.interests),
        networkingGoals:
            _strList(row['networking_goals'], fallback.networkingGoals),
        discoveryEnabled:
            (row['discovery_enabled'] as bool?) ?? fallback.discoveryEnabled,
        showApproxPresence: remoteApprox ?? fallback.showApproxPresence,
        autoPauseHours: remoteAutoPause ?? fallback.autoPauseHours,
        isPublic: (row['is_public'] as bool?) ?? fallback.isPublic,
        showBio: (row['show_bio'] as bool?) ?? fallback.showBio,
        showExperience:
            (row['show_experience'] as bool?) ?? fallback.showExperience,
        showProjects: (row['show_projects'] as bool?) ?? fallback.showProjects,
        showSocialLinks:
            (row['show_social_links'] as bool?) ?? fallback.showSocialLinks,
      );
      return readPortfolio(profile, row);
    } catch (error) {
      debugPrint('Supabase fetchOwnProfile failed: $error');
      return null;
    }
  }

  Future<void> setDiscovery(String uid, bool enabled) async {
    if (client.auth.currentUser?.id != uid) return;
    try {
      await client
          .from('profiles')
          .update({'discovery_enabled': enabled}).eq('id', uid);
    } catch (error) {
      debugPrint('Discovery sync failed: $error');
    }
  }

  Future<bool> pushOwnProfile(
    UserProfile profile, {
    Map<String, List<String>> removed = const {},
  }) async {
    final uid = profile.id.trim();
    if (!isValidUuid(uid) || client.auth.currentUser?.id != uid) return false;
    final avatar = profile.avatarUrl;
    final cover = profile.coverUrl;
    final safeAvatar =
        avatar != null && avatar.toLowerCase().startsWith('https://')
            ? avatar
            : null;
    final safeCover =
        cover != null && cover.toLowerCase().startsWith('https://')
            ? cover
            : null;

    final payload = <String, dynamic>{
      'display_name': profile.displayName.trim(),
      'handle': profile.handle.trim(),
      'avatar_style': profile.avatarStyle,
      'availability_tag': profile.availabilityTag.trim(),
      'headline': profile.headline.trim(),
      'bio': profile.bio.trim(),
      'role_label': profile.roleLabel.trim(),
      'status_label': profile.statusLabel.trim(),
      'experience_summary': profile.experienceSummary.trim(),
      'skills': profile.skills,
      'wanted_skills': profile.wantedSkills,
      'interests': profile.interests,
      'networking_goals': profile.networkingGoals,
      'discovery_enabled': profile.discoveryEnabled && profile.isPublic,
      'show_approx_presence': profile.showApproxPresence,
      'auto_pause_hours': profile.autoPauseHours.clamp(1, 12).toInt(),
      'is_public': profile.isPublic,
      'show_bio': profile.showBio,
      'show_experience': profile.showExperience,
      'show_projects': profile.showProjects,
      'show_social_links': profile.showSocialLinks,
      if (safeAvatar != null || avatar == null) 'avatar_url': safeAvatar,
      if (safeCover != null) 'cover_url': safeCover,
    };

    try {
      final sections = portfolioRows(profile);
      await client
          .from('profiles')
          .update(payload)
          .eq('id', uid)
          .select('id')
          .single();
      for (final table in portfolioTables) {
        final entries = sections[table]!;
        if (entries.isNotEmpty) {
          await client.from(table).upsert(entries, onConflict: 'id');
        }
        final obsolete = (removed[table] ?? const <String>[])
            .map((id) => portfolioId(uid, table, id))
            .where((id) => !entries.any((entry) => entry['id'] == id))
            .toList();
        if (obsolete.isNotEmpty) {
          await client
              .from(table)
              .delete()
              .eq('user_id', uid)
              .inFilter('id', obsolete);
        }
      }
      return true;
    } catch (error) {
      debugPrint('Supabase pushOwnProfile failed: $error');
      return false;
    }
  }

  /// Resolves a peer's public profile from Supabase by UUID or display name.
  ///
  /// Used to hydrate rich profile details and HD photos on Nearby Discovery,
  /// connected profiles, and BLE->Supabase chat fallback.
  Future<UserProfile?> fetchPeerProfile({
    required UserProfile fallback,
  }) async {
    try {
      Map<String, dynamic>? row;
      final id = fallback.id.trim();
      if (isValidUuid(id)) {
        final query =
            client.from('profiles').select(_profileFields).eq('id', id);
        row = await query.maybeSingle();
      } else {
        final name = fallback.displayName.trim();
        if (name.isEmpty) return null;
        final rows = await client
            .from('profiles')
            .select(_profileFields)
            .eq('display_name', name)
            .limit(2);
        if (rows.length == 1 &&
            rows.first['id'] != client.auth.currentUser?.id) {
          final handle = (rows.first['handle'] as String? ?? '').trim();
          if (handle.isNotEmpty &&
              fallback.handle.isNotEmpty &&
              handle.toLowerCase() != fallback.handle.toLowerCase()) {
            return null;
          }
          row = rows.first;
        }
      }
      if (row == null) return null;

      final remoteId = (row['id'] as String?)?.trim() ?? '';
      final remoteName = (row['display_name'] as String?)?.trim() ?? '';
      final remoteHandle = (row['handle'] as String?)?.trim() ?? '';
      final remoteAvail = (row['availability_tag'] as String?)?.trim() ?? '';
      final remoteHeadline = (row['headline'] as String?)?.trim() ?? '';
      final remoteBio = (row['bio'] as String?)?.trim() ?? '';
      final remoteRole = (row['role_label'] as String?)?.trim() ?? '';
      final remoteStatus = (row['status_label'] as String?)?.trim() ?? '';
      final remoteExp = (row['experience_summary'] as String?)?.trim() ?? '';
      final nextHeadline =
          remoteHeadline.isNotEmpty ? remoteHeadline : fallback.headline;
      final nextHandle =
          remoteHandle.isNotEmpty ? remoteHandle : fallback.handle;
      final nextAvail =
          remoteAvail.isNotEmpty ? remoteAvail : fallback.availabilityTag;

      final profile = fallback.copyWith(
        id: isValidUuid(remoteId) ? remoteId : fallback.id,
        displayName: remoteName.isNotEmpty ? remoteName : fallback.displayName,
        handle: nextHandle,
        availabilityTag: nextAvail,
        headline: nextHeadline,
        bio: row['show_bio'] == false ? '' : remoteBio,
        isPublic: row['is_public'] == true,
        showBio: row['show_bio'] == true,
        showExperience: row['show_experience'] == true,
        showProjects: row['show_projects'] == true,
        showSocialLinks: row['show_social_links'] == true,
        avatarStyle: row['avatar_style'] as String? ?? fallback.avatarStyle,
        avatarUrl: _pickHttps(row['avatar_url'], fallback.avatarUrl),
        clearAvatarUrl: row['avatar_url'] == null &&
            (fallback.avatarUrl?.startsWith('https://') ?? false),
        coverUrl: _pickHttps(row['cover_url'], fallback.coverUrl),
        roleLabel: remoteRole.isNotEmpty ? remoteRole : fallback.roleLabel,
        statusLabel:
            remoteStatus.isNotEmpty ? remoteStatus : fallback.statusLabel,
        experienceSummary: row['show_experience'] == true ? remoteExp : '',
        skills: _strList(row['skills'], fallback.skills),
        wantedSkills: _strList(row['wanted_skills'], fallback.wantedSkills),
        interests: _strList(row['interests'], fallback.interests),
        networkingGoals:
            _strList(row['networking_goals'], fallback.networkingGoals),
      );
      return readPortfolio(profile, row);
    } catch (error) {
      debugPrint('Supabase fetchPeerProfile failed: $error');
      return null;
    }
  }
}
