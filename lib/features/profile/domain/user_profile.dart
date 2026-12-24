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
/// Never stores raw image bytes; uses storage URLs only.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    this.headline = '',
    this.bio = '',
    this.avatarUrl,
    this.coverUrl,
    this.roleLabel = '',
    this.statusLabel = '',
    this.experienceSummary = '',
    this.interests = const [],
    this.networkingGoals = const [],
    this.skills = const [],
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
  final String headline;
  final String bio;
  final String? avatarUrl;
  final String? coverUrl;
  final String roleLabel;
  final String statusLabel;
  final String experienceSummary;
  final List<String> interests;
  final List<String> networkingGoals;
  final List<String> skills;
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

  UserProfile copyWith({
    String? displayName,
    String? headline,
    String? bio,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? coverUrl,
    bool clearCoverUrl = false,
    String? roleLabel,
    String? statusLabel,
    String? experienceSummary,
    List<String>? interests,
    List<String>? networkingGoals,
    List<String>? skills,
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
      id: id,
      displayName: displayName ?? this.displayName,
      headline: headline ?? this.headline,
      bio: bio ?? this.bio,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      coverUrl: clearCoverUrl ? null : (coverUrl ?? this.coverUrl),
      roleLabel: roleLabel ?? this.roleLabel,
      statusLabel: statusLabel ?? this.statusLabel,
      experienceSummary: experienceSummary ?? this.experienceSummary,
      interests: interests ?? this.interests,
      networkingGoals: networkingGoals ?? this.networkingGoals,
      skills: skills ?? this.skills,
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
