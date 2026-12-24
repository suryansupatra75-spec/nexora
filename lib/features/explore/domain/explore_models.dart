enum OpportunityKind { need, offer }

class Opportunity {
  const Opportunity({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.kind,
    required this.category,
    required this.title,
    required this.description,
    this.tags = const [],
    this.visibleNearby = true,
    required this.createdAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final OpportunityKind kind;
  final String category;
  final String title;
  final String description;
  final List<String> tags;
  final bool visibleNearby;
  final DateTime createdAt;
}

class SkillExchangeProfile {
  const SkillExchangeProfile({
    required this.userId,
    required this.displayName,
    required this.headline,
    required this.canTeach,
    required this.wantToLearn,
  });

  final String userId;
  final String displayName;
  final String headline;
  final List<String> canTeach;
  final List<String> wantToLearn;
}

class SkillMatch {
  const SkillMatch({
    required this.peer,
    required this.theyTeachYou,
    required this.youTeachThem,
  });

  final SkillExchangeProfile peer;
  final List<String> theyTeachYou;
  final List<String> youTeachThem;
}

class ExploreFailure implements Exception {
  const ExploreFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Backend-agnostic repository for Opportunity Radar & Skill Exchange.
/// Mirrors PostgreSQL constraints & RLS rules in the initial schema migration.
abstract class ExploreRepository {
  List<Opportunity> get opportunities;
  Set<String> get expressedInterestIds;
  Set<String> get savedOpportunityIds;
  List<String> get myTeachingSkills;
  List<String> get myLearningSkills;
  Set<String> get requestedSwapPeerIds;
  Stream<void> get changes;

  Future<Opportunity> createOpportunity({
    required String authorId,
    required String authorName,
    required OpportunityKind kind,
    required String category,
    required String title,
    required String description,
    required List<String> tags,
    required bool visibleNearby,
  });

  Future<void> toggleInterest({
    required String currentUserId,
    required String opportunityId,
  });

  Future<void> toggleSaved(String opportunityId);

  Future<void> updateMySkills({
    required List<String> canTeach,
    required List<String> wantToLearn,
  });

  List<SkillMatch> findComplementaryMatches();

  Future<void> requestSkillSwap(String peerUserId);
  void dispose();
}
