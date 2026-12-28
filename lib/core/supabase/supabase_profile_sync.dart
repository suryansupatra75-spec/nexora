import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/profile/domain/user_profile.dart';

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool isValidUuid(String value) => _uuidPattern.hasMatch(value.trim());

/// Syncs the authenticated user's profile with `public.profiles` under RLS.
///
/// Only `https://` image URLs are persisted to Postgres; local device file
/// paths stay strictly on-device until uploaded to Supabase Storage.
class SupabaseProfileSync {
  SupabaseProfileSync({required this.client});

  final SupabaseClient client;

  Future<UserProfile?> fetchOwnProfile(
    String userId, {
    required UserProfile fallback,
  }) async {
    if (!isValidUuid(userId)) return null;
    try {
      final query = client.from('profiles').select().eq('id', userId);
      final row = await query.maybeSingle();
      if (row == null) return null;

      String? pickHttps(Object? raw, String? local) {
        if (raw is String && raw.toLowerCase().startsWith('https://')) {
          return raw;
        }
        return local;
      }

      List<String> strList(Object? raw, List<String> local) {
        if (raw is List) {
          return raw.whereType<String>().toList(growable: false);
        }
        return local;
      }

      final remoteName = (row['display_name'] as String?)?.trim() ?? '';
      final remoteExp = row['experience_summary'] as String?;
      final remoteApprox = row['show_approx_presence'] as bool?;
      final remoteAutoPause = (row['auto_pause_hours'] as num?)?.toInt();
      return fallback.copyWith(
        id: userId,
        displayName: remoteName.isNotEmpty ? remoteName : fallback.displayName,
        headline: (row['headline'] as String?) ?? fallback.headline,
        bio: (row['bio'] as String?) ?? fallback.bio,
        avatarUrl: pickHttps(row['avatar_url'], fallback.avatarUrl),
        coverUrl: pickHttps(row['cover_url'], fallback.coverUrl),
        roleLabel: (row['role_label'] as String?) ?? fallback.roleLabel,
        statusLabel: (row['status_label'] as String?) ?? fallback.statusLabel,
        experienceSummary: remoteExp ?? fallback.experienceSummary,
        interests: strList(row['interests'], fallback.interests),
        networkingGoals:
            strList(row['networking_goals'], fallback.networkingGoals),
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
    } catch (_) {
      return null;
    }
  }

  Future<void> pushOwnProfile(UserProfile profile) async {
    if (!isValidUuid(profile.id)) return;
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
      'headline': profile.headline.trim(),
      'bio': profile.bio.trim(),
      'role_label': profile.roleLabel.trim(),
      'status_label': profile.statusLabel.trim(),
      'experience_summary': profile.experienceSummary.trim(),
      'interests': profile.interests,
      'networking_goals': profile.networkingGoals,
      'discovery_enabled': profile.discoveryEnabled,
      'show_approx_presence': profile.showApproxPresence,
      'auto_pause_hours': profile.autoPauseHours.clamp(1, 12).toInt(),
      'is_public': profile.isPublic,
      'show_bio': profile.showBio,
      'show_experience': profile.showExperience,
      'show_projects': profile.showProjects,
      'show_social_links': profile.showSocialLinks,
      if (safeAvatar != null) 'avatar_url': safeAvatar,
      if (safeCover != null) 'cover_url': safeCover,
    };

    try {
      await client.from('profiles').update(payload).eq('id', profile.id);
    } catch (_) {
      // Keep local edits intact when offline.
    }
  }
}
