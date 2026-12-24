/// User profile & privacy settings mirroring `public.profiles` in PostgreSQL.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    this.headline = '',
    this.bio = '',
    this.interests = const [],
    this.networkingGoals = const [],
    this.discoveryEnabled = false,
    this.showApproxPresence = true,
    this.autoPauseHours = 1,
  });

  final String id;
  final String displayName;
  final String headline;
  final String bio;
  final List<String> interests;
  final List<String> networkingGoals;

  /// Always OFF by default per Rule 8.
  final bool discoveryEnabled;
  final bool showApproxPresence;
  final int autoPauseHours;

  UserProfile copyWith({
    String? displayName,
    String? headline,
    String? bio,
    List<String>? interests,
    List<String>? networkingGoals,
    bool? discoveryEnabled,
    bool? showApproxPresence,
    int? autoPauseHours,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      headline: headline ?? this.headline,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      networkingGoals: networkingGoals ?? this.networkingGoals,
      discoveryEnabled: discoveryEnabled ?? this.discoveryEnabled,
      showApproxPresence: showApproxPresence ?? this.showApproxPresence,
      autoPauseHours: autoPauseHours ?? this.autoPauseHours,
    );
  }
}
