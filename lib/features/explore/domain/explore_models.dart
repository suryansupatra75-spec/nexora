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

  Opportunity copyWith({
    String? authorName,
    OpportunityKind? kind,
    String? category,
    String? title,
    String? description,
    List<String>? tags,
    bool? visibleNearby,
  }) {
    return Opportunity(
      id: id,
      authorId: authorId,
      authorName: authorName ?? this.authorName,
      kind: kind ?? this.kind,
      category: category ?? this.category,
      title: title ?? this.title,
      description: description ?? this.description,
      tags: tags ?? this.tags,
      visibleNearby: visibleNearby ?? this.visibleNearby,
      createdAt: createdAt,
    );
  }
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
  Set<String> get radarPeerIds;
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

  Future<Opportunity> updateOpportunity({
    required String opportunityId,
    required OpportunityKind kind,
    required String category,
    required String title,
    required String description,
    required List<String> tags,
    required bool visibleNearby,
    String? currentUserId,
  });

  Future<void> deleteOpportunity(
    String opportunityId, {
    String? currentUserId,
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

  void syncPeerProfiles(List<SkillExchangeProfile> peers);

  List<SkillMatch> findComplementaryMatches({String? excludeUserId});

  Future<void> requestSkillSwap(String peerUserId);
  Future<void> withdrawSkillSwap(String peerUserId);
  Future<void> reset({bool clearStorage = true});
  void dispose();
}
