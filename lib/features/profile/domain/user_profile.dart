import 'profile_sections.dart';

/// Supported social platforms matching `public.social_links.platform`.
enum SocialPlatform {
  youtube('YouTube'),
  github('GitHub'),
  linkedin('LinkedIn'),
  instagram('Instagram'),
  portfolio('Portfolio'),
  x('X'),
  website('Website');

  const SocialPlatform(this.label);
  final String label;
}

class SocialLink {
  const SocialLink({
    required this.id,
    required this.platform,
    required this.label,
    required this.url,
    this.isVisible = true,
    this.displayOrder = 0,
  });

  final String id;
  final SocialPlatform platform;
  final String label;
  final String url;
  final bool isVisible;
  final int displayOrder;

  SocialLink copyWith({
    SocialPlatform? platform,
    String? label,
    String? url,
    bool? isVisible,
    int? displayOrder,
  }) {
    return SocialLink(
      id: id,
      platform: platform ?? this.platform,
      label: label ?? this.label,
      url: url ?? this.url,
      isVisible: isVisible ?? this.isVisible,
      displayOrder: displayOrder ?? this.displayOrder,
    );
  }
}

/// User profile & privacy settings mirroring `public.profiles` in PostgreSQL.
/// Never stores raw image bytes; uses storage URLs or app-private file paths.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    this.handle = '',
    this.availabilityTag = '',
    this.headline = '',
    this.bio = '',
    this.avatarStyle = 'plain',
    this.avatarUrl,
    this.coverUrl,
    this.galleryPaths = const [],
    this.roleLabel = '',
    this.statusLabel = '',
    this.experienceSummary = '',
    this.experiences = const [],
    this.education = const [],
    this.projects = const [],
    this.interests = const [],
    this.networkingGoals = const [],
    this.skills = const [],
    this.wantedSkills = const [],
    this.socialLinks = const [],
    this.discoveryEnabled = false,
    this.showApproxPresence = true,
    this.autoPauseHours = 1,
    this.isPublic = true,
    this.showBio = true,
    this.showExperience = true,
    this.showProjects = true,
    this.showSocialLinks = true,
  });

  final String id;
  final String displayName;
  final String handle;
  final String availabilityTag;
  final String headline;
  final String bio;
  final String avatarStyle;
  final String? avatarUrl;
  final String? coverUrl;
  final List<String> galleryPaths;
  final String roleLabel;
  final String statusLabel;
  final String experienceSummary;
  final List<ExperienceEntry> experiences;
  final List<EducationEntry> education;
  final List<ProjectEntry> projects;
  final List<String> interests;
  final List<String> networkingGoals;
  final List<String> skills;
  final List<String> wantedSkills;
  final List<SocialLink> socialLinks;

  /// Always OFF by default per Rule 8.
  final bool discoveryEnabled;
  final bool showApproxPresence;
  final int autoPauseHours;

  /// Granular visibility flags mirroring `public.profiles`.
  final bool isPublic;
  final bool showBio;
  final bool showExperience;
  final bool showProjects;
  final bool showSocialLinks;

  /// Returns only links marked visible by the owner.
  List<SocialLink> get publicSocialLinks => showSocialLinks
      ? socialLinks.where((l) => l.isVisible).toList(growable: false)
      : const [];

  /// Returns only projects marked public when `showProjects` is enabled.
  List<ProjectEntry> get publicProjects => showProjects
      ? projects.where((p) => p.isPublic).toList(growable: false)
      : const [];

  bool get _hasAvatar => (avatarUrl ?? '').trim().isNotEmpty;
  bool get _hasCover => (coverUrl ?? '').trim().isNotEmpty;
  bool get _hasGallery => galleryPaths.isNotEmpty;
  bool get _hasHeadline => headline.trim().isNotEmpty;
  bool get _hasBio => bio.trim().isNotEmpty;
  bool get _hasTwoTags => (skills.length + interests.length) >= 2;

  /// Honest profile completeness across avatar, cover, gallery, headline,
  /// bio, and at least 2 combined skills/interests.
  int get completionPercent {
    var done = 0;
    if (_hasAvatar) done++;
    if (_hasCover) done++;
    if (_hasGallery) done++;
    if (_hasHeadline) done++;
    if (_hasBio) done++;
    if (_hasTwoTags) done++;
    return ((done / 6) * 100).round();
  }

  /// Next concise prompt to improve profile completeness.
  String get nextMissingPrompt {
    if (!_hasAvatar) return 'Add photo';
    if (!_hasHeadline) return 'Add headline';
    if (!_hasBio) return 'Add bio';
    if (!_hasCover) return 'Add cover';
    if (!_hasGallery) return 'Add gallery photo';
    if (!_hasTwoTags) return 'Add 2+ skills';
    return '';
  }

  /// Safe lowercase handle (`a-z0-9_`), falling back to displayName slug.
  String get effectiveHandle {
    final explicit = _sanitizeHandle(handle);
    if (explicit.isNotEmpty) return explicit;
    final fromName = _sanitizeHandle(displayName);
    if (fromName.isNotEmpty) return fromName;
    return 'nexora_member';
  }

  static String _sanitizeHandle(String raw) {
    final cleaned = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^@+'), '')
        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned;
  }

  /// Opted-in public profile card served over read-only BLE GATT while
  /// discovery is active. Never includes email, phone, or permanent IDs.
  Map<String, Object?> toBlePreview() {
    if (!isPublic) return const <String, Object?>{};
    return {
      'displayName': displayName.trim(),
      'headline': headline.trim(),
      if (showBio) 'bio': bio.trim(),
      'roleLabel': roleLabel.trim(),
      'statusLabel': statusLabel.trim(),
      'availabilityTag': availabilityTag.trim(),
      'handle': effectiveHandle,
      'skills': skills.take(4).toList(),
      'interests': interests.take(4).toList(),
    };
  }

  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'displayName': displayName,
      'handle': handle,
      'availabilityTag': availabilityTag,
      'headline': headline,
      'bio': bio,
      'avatarStyle': avatarStyle,
      'avatarUrl': avatarUrl,
      'coverUrl': coverUrl,
      'galleryPaths': galleryPaths,
      'roleLabel': roleLabel,
      'statusLabel': statusLabel,
      'experienceSummary': experienceSummary,
      'experiences': experiences.map((e) => e.toJson()).toList(),
      'education': education.map((e) => e.toJson()).toList(),
      'projects': projects.map((p) => p.toJson()).toList(),
      'interests': interests,
      'networkingGoals': networkingGoals,
      'skills': skills,
      'wantedSkills': wantedSkills,
      'socialLinks': socialLinks
          .map(
            (l) => {
              'id': l.id,
              'platform': l.platform.name,
              'label': l.label,
              'url': l.url,
              'isVisible': l.isVisible,
              'displayOrder': l.displayOrder,
            },
          )
          .toList(),
      'discoveryEnabled': discoveryEnabled,
      'showApproxPresence': showApproxPresence,
      'autoPauseHours': autoPauseHours,
      'isPublic': isPublic,
      'showBio': showBio,
      'showExperience': showExperience,
      'showProjects': showProjects,
      'showSocialLinks': showSocialLinks,
    };
  }

  factory UserProfile.fromLocalJson(Map<String, dynamic> json) {
    String asString(Object? raw, {String fallback = ''}) {
      return raw is String ? raw : fallback;
    }

    bool asBool(Object? raw, {bool fallback = false}) {
      return raw is bool ? raw : fallback;
    }

    int asInt(Object? raw, {int fallback = 0}) {
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
      return fallback;
    }

    String? asNullableString(Object? raw) {
      if (raw is String && raw.isNotEmpty) return raw;
      return null;
    }

    List<String> strList(Object? raw) {
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }

    List<SocialLink> parseLinks(Object? raw) {
      if (raw is! List) return const [];
      final out = <SocialLink>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final id = asString(item['id']).trim();
        final label = asString(item['label']).trim();
        final url = asString(item['url']).trim();
        if (id.isEmpty || url.isEmpty) continue;
        final rawPlatform = asString(item['platform']);
        final platform = SocialPlatform.values.firstWhere(
          (p) => p.name == rawPlatform,
          orElse: () => SocialPlatform.website,
        );
        out.add(
          SocialLink(
            id: id,
            platform: platform,
            label: label.isEmpty ? platform.label : label,
            url: url,
            isVisible: asBool(item['isVisible'], fallback: true),
            displayOrder: asInt(item['displayOrder']),
          ),
        );
      }
      return out;
    }

    List<T> parseEntries<T>(
      Object? raw,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      if (raw is! List) return const [];
      final out = <T>[];
      for (final item in raw) {
        if (item is Map) {
          final safeMap = <String, dynamic>{
            for (final entry in item.entries)
              if (entry.key is String) entry.key as String: entry.value,
          };
          out.add(fromJson(safeMap));
        }
      }
      return out;
    }

    return UserProfile(
      id: asString(json['id']),
      displayName: asString(json['displayName']),
      handle: asString(json['handle']),
      availabilityTag: asString(json['availabilityTag']),
      headline: asString(json['headline']),
      bio: asString(json['bio']),
      avatarStyle: json['avatarStyle'] is String
          ? json['avatarStyle'] as String
          : 'plain',
      avatarUrl: asNullableString(json['avatarUrl']),
      coverUrl: asNullableString(json['coverUrl']),
      galleryPaths: strList(json['galleryPaths']),
      roleLabel: asString(json['roleLabel']),
      statusLabel: asString(json['statusLabel']),
      experienceSummary: asString(json['experienceSummary']),
      experiences: parseEntries(json['experiences'], ExperienceEntry.fromJson),
      education: parseEntries(json['education'], EducationEntry.fromJson),
      projects: parseEntries(json['projects'], ProjectEntry.fromJson),
      interests: strList(json['interests']),
      networkingGoals: strList(json['networkingGoals']),
      skills: strList(json['skills']),
      wantedSkills: strList(json['wantedSkills']),
      socialLinks: parseLinks(json['socialLinks']),
      discoveryEnabled: asBool(json['discoveryEnabled']),
      showApproxPresence: asBool(json['showApproxPresence'], fallback: true),
      autoPauseHours: asInt(json['autoPauseHours'], fallback: 1),
      isPublic: asBool(json['isPublic'], fallback: true),
      showBio: asBool(json['showBio'], fallback: true),
      showExperience: asBool(json['showExperience'], fallback: true),
      showProjects: asBool(json['showProjects'], fallback: true),
      showSocialLinks: asBool(json['showSocialLinks'], fallback: true),
    );
  }

  UserProfile copyWith({
    String? id,
    String? displayName,
    String? handle,
    String? availabilityTag,
    String? headline,
    String? bio,
    String? avatarStyle,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? coverUrl,
    bool clearCoverUrl = false,
    List<String>? galleryPaths,
    String? roleLabel,
    String? statusLabel,
    String? experienceSummary,
    List<ExperienceEntry>? experiences,
    List<EducationEntry>? education,
    List<ProjectEntry>? projects,
    List<String>? interests,
    List<String>? networkingGoals,
    List<String>? skills,
    List<String>? wantedSkills,
    List<SocialLink>? socialLinks,
    bool? discoveryEnabled,
    bool? showApproxPresence,
    int? autoPauseHours,
    bool? isPublic,
    bool? showBio,
    bool? showExperience,
    bool? showProjects,
    bool? showSocialLinks,
  }) {
    return UserProfile(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      handle: handle ?? this.handle,
      availabilityTag: availabilityTag ?? this.availabilityTag,
      headline: headline ?? this.headline,
      bio: bio ?? this.bio,
      avatarStyle: avatarStyle ?? this.avatarStyle,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      coverUrl: clearCoverUrl ? null : (coverUrl ?? this.coverUrl),
      galleryPaths: galleryPaths ?? this.galleryPaths,
      roleLabel: roleLabel ?? this.roleLabel,
      statusLabel: statusLabel ?? this.statusLabel,
      experienceSummary: experienceSummary ?? this.experienceSummary,
      experiences: experiences ?? this.experiences,
      education: education ?? this.education,
      projects: projects ?? this.projects,
      interests: interests ?? this.interests,
      networkingGoals: networkingGoals ?? this.networkingGoals,
      skills: skills ?? this.skills,
      wantedSkills: wantedSkills ?? this.wantedSkills,
      socialLinks: socialLinks ?? this.socialLinks,
      discoveryEnabled: discoveryEnabled ?? this.discoveryEnabled,
      showApproxPresence: showApproxPresence ?? this.showApproxPresence,
      autoPauseHours: autoPauseHours ?? this.autoPauseHours,
      isPublic: isPublic ?? this.isPublic,
      showBio: showBio ?? this.showBio,
      showExperience: showExperience ?? this.showExperience,
      showProjects: showProjects ?? this.showProjects,
      showSocialLinks: showSocialLinks ?? this.showSocialLinks,
    );
  }
}
