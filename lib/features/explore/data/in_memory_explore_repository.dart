import 'dart:async';

import '../../../core/storage/local_store.dart';
import '../domain/explore_models.dart';

/// Deterministic in-memory ExploreRepository for preview mode and tests.
/// Optionally persists opportunities, bookmarks, and skills via [LocalStore].
class InMemoryExploreRepository implements ExploreRepository {
  InMemoryExploreRepository({
    List<Opportunity>? initialOpportunities,
    List<SkillExchangeProfile>? peerProfiles,
    List<String>? initialTeachingSkills,
    List<String>? initialLearningSkills,
    LocalStore? localStore,
  })  : _opportunities =
            List<Opportunity>.from(initialOpportunities ?? const []),
        _peerProfiles =
            List<SkillExchangeProfile>.from(peerProfiles ?? const []),
        _teachingSkills = _normalizeList(initialTeachingSkills ?? const []),
        _learningSkills = _normalizeList(initialLearningSkills ?? const []),
        _localStore = localStore;

  static const String storageKey = 'explore_state';

  final LocalStore? _localStore;
  final List<Opportunity> _opportunities;
  final List<SkillExchangeProfile> _peerProfiles;
  final Set<String> _expressedInterestIds = {};
  final Set<String> _savedOpportunityIds = {};
  final Set<String> _requestedSwapPeerIds = {};
  List<String> _teachingSkills;
  List<String> _learningSkills;
  final _changesController = StreamController<void>.broadcast();
  int _nextId = 1;

  Future<void> restore() async {
    final store = _localStore;
    if (store == null) return;
    final json = await store.readJson(storageKey);
    if (json == null) return;
    List<String> strList(Object? raw) {
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }

    final rawOpps = json['opportunities'];
    if (rawOpps is List) {
      _opportunities.clear();
      for (final item in rawOpps) {
        if (item is! Map) continue;
        final id = (item['id'] as String?)?.trim() ?? '';
        final title = (item['title'] as String?)?.trim() ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final kindName = (item['kind'] as String?) ?? 'need';
        final kind = OpportunityKind.values.firstWhere(
          (k) => k.name == kindName,
          orElse: () => OpportunityKind.need,
        );
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        _opportunities.add(
          Opportunity(
            id: id,
            authorId: (item['authorId'] as String?) ?? '',
            authorName: (item['authorName'] as String?) ?? 'NEXORA Member',
            kind: kind,
            category: (item['category'] as String?) ?? 'General',
            title: title,
            description: (item['description'] as String?) ?? '',
            tags: strList(item['tags']),
            visibleNearby: (item['visibleNearby'] as bool?) ?? true,
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
          ),
        );
      }
      _nextId = _opportunities.length + 1;
    }
    _expressedInterestIds
      ..clear()
      ..addAll(strList(json['expressedInterestIds']));
    _savedOpportunityIds
      ..clear()
      ..addAll(strList(json['savedOpportunityIds']));
    _requestedSwapPeerIds
      ..clear()
      ..addAll(strList(json['requestedSwapPeerIds']));
    _teachingSkills = _normalizeList(strList(json['teachingSkills']));
    _learningSkills = _normalizeList(strList(json['learningSkills']));
    if (!_changesController.isClosed) _changesController.add(null);
  }

  void _persist() {
    final store = _localStore;
    if (store == null) return;
    store.writeJson(storageKey, {
      'opportunities': _opportunities
          .map(
            (o) => {
              'id': o.id,
              'authorId': o.authorId,
              'authorName': o.authorName,
              'kind': o.kind.name,
              'category': o.category,
              'title': o.title,
              'description': o.description,
              'tags': o.tags,
              'visibleNearby': o.visibleNearby,
              'createdAtIso': o.createdAt.toUtc().toIso8601String(),
            },
          )
          .toList(),
      'expressedInterestIds': _expressedInterestIds.toList(),
      'savedOpportunityIds': _savedOpportunityIds.toList(),
      'requestedSwapPeerIds': _requestedSwapPeerIds.toList(),
      'teachingSkills': _teachingSkills,
      'learningSkills': _learningSkills,
    });
  }

  static List<String> _normalizeList(List<String> values) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in values) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final key = trimmed.toLowerCase();
      if (seen.add(key)) result.add(trimmed);
    }
    return result;
  }

  @override
  List<Opportunity> get opportunities {
    final list = List<Opportunity>.from(_opportunities)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Set<String> get expressedInterestIds =>
      Set.unmodifiable(_expressedInterestIds);

  @override
  Set<String> get savedOpportunityIds => Set.unmodifiable(_savedOpportunityIds);

  @override
  List<String> get myTeachingSkills => List.unmodifiable(_teachingSkills);

  @override
  List<String> get myLearningSkills => List.unmodifiable(_learningSkills);

  @override
  Set<String> get requestedSwapPeerIds =>
      Set.unmodifiable(_requestedSwapPeerIds);

  @override
  Stream<void> get changes => _changesController.stream;

  void _notify() {
    _persist();
    if (!_changesController.isClosed) _changesController.add(null);
  }

  @override
  Future<Opportunity> createOpportunity({
    required String authorId,
    required String authorName,
    required OpportunityKind kind,
    required String category,
    required String title,
    required String description,
    required List<String> tags,
    required bool visibleNearby,
  }) async {
    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    final cleanCategory = category.trim();

    if (cleanTitle.length < 3 || cleanTitle.length > 120) {
      throw const ExploreFailure('Title must be between 3 and 120 characters.');
    }
    if (cleanDescription.length < 10 || cleanDescription.length > 2000) {
      throw const ExploreFailure(
        'Description must be between 10 and 2000 characters.',
      );
    }
    if (cleanCategory.isEmpty) {
      throw const ExploreFailure('Select a category.');
    }

    final opportunity = Opportunity(
      id: 'opp-${_nextId++}',
      authorId: authorId,
      authorName:
          authorName.trim().isEmpty ? 'NEXORA Member' : authorName.trim(),
      kind: kind,
      category: cleanCategory,
      title: cleanTitle,
      description: cleanDescription,
      tags: _normalizeList(tags),
      visibleNearby: visibleNearby,
      createdAt: DateTime.now().toUtc(),
    );
    _opportunities.add(opportunity);
    _notify();
    return opportunity;
  }

  @override
  Future<void> toggleInterest({
    required String currentUserId,
    required String opportunityId,
  }) async {
    final opp = _opportunities.cast<Opportunity?>().firstWhere(
          (o) => o?.id == opportunityId,
          orElse: () => null,
        );
    if (opp == null) throw const ExploreFailure('Opportunity not found.');
    if (opp.authorId == currentUserId) {
      throw const ExploreFailure(
        'You cannot express interest in your own post.',
      );
    }

    if (!_expressedInterestIds.remove(opportunityId)) {
      _expressedInterestIds.add(opportunityId);
    }
    _notify();
  }

  @override
  Future<void> toggleSaved(String opportunityId) async {
    final exists = _opportunities.any((o) => o.id == opportunityId);
    if (!exists) throw const ExploreFailure('Opportunity not found.');

    if (!_savedOpportunityIds.remove(opportunityId)) {
      _savedOpportunityIds.add(opportunityId);
    }
    _notify();
  }

  @override
  Future<void> updateMySkills({
    required List<String> canTeach,
    required List<String> wantToLearn,
  }) async {
    _teachingSkills = _normalizeList(canTeach);
    _learningSkills = _normalizeList(wantToLearn);
    _notify();
  }

  @override
  List<SkillMatch> findComplementaryMatches() {
    final myTeachLower = _teachingSkills.map((s) => s.toLowerCase()).toSet();
    final myLearnLower = _learningSkills.map((s) => s.toLowerCase()).toSet();

    final matches = <SkillMatch>[];
    for (final peer in _peerProfiles) {
      final theyTeachYou = peer.canTeach
          .where((s) => myLearnLower.contains(s.toLowerCase()))
          .toList();
      final youTeachThem = peer.wantToLearn
          .where((s) => myTeachLower.contains(s.toLowerCase()))
          .toList();

      if (theyTeachYou.isNotEmpty || youTeachThem.isNotEmpty) {
        matches.add(
          SkillMatch(
            peer: peer,
            theyTeachYou: theyTeachYou,
            youTeachThem: youTeachThem,
          ),
        );
      }
    }
    return matches;
  }

  @override
  Future<void> requestSkillSwap(String peerUserId) async {
    if (_requestedSwapPeerIds.contains(peerUserId)) return;
    _requestedSwapPeerIds.add(peerUserId);
    _notify();
  }

  @override
  void dispose() {
    _changesController.close();
  }
}
