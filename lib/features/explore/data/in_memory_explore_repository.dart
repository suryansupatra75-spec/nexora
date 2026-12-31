import 'dart:async';

import '../../../core/storage/local_store.dart';
import '../../../core/supabase/supabase_explore_sync.dart';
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
    SupabaseExploreSync? remoteSync,
  })  : _opportunities =
            List<Opportunity>.from(initialOpportunities ?? const []),
        _peerProfiles =
            List<SkillExchangeProfile>.from(peerProfiles ?? const []),
        _teachingSkills = _normalizeList(initialTeachingSkills ?? const []),
        _learningSkills = _normalizeList(initialLearningSkills ?? const []),
        _localStore = localStore,
        _remoteSync = remoteSync;

  static const String storageKey = 'explore_state';
  static const int maxTags = 8;
  static const int maxTagLength = 24;
  static const String defaultCategory = 'Collaboration';

  final LocalStore? _localStore;
  final SupabaseExploreSync? _remoteSync;

  Future<void> hydrateRemote() async {
    final sync = _remoteSync;
    if (sync == null) return;
    final generation = _generation;
    final remote = await sync.fetchActiveOpportunities();
    if (generation != _generation || _changesController.isClosed) return;
    if (remote.isEmpty) return;
    var changed = false;
    for (final opp in remote) {
      if (_opportunities.any((o) => o.id == opp.id)) continue;
      _opportunities.add(opp);
      changed = true;
    }
    if (changed) _notify();
  }

  final List<Opportunity> _opportunities;
  final List<SkillExchangeProfile> _peerProfiles;
  final Set<String> _expressedInterestIds = {};
  final Set<String> _savedOpportunityIds = {};
  final Set<String> _requestedSwapPeerIds = {};
  final Set<String> _deletedDuringRaceIds = {};
  final Set<String> _removedSavedIds = {};
  final Set<String> _removedInterestIds = {};
  List<String> _teachingSkills;
  List<String> _learningSkills;
  final _changesController = StreamController<void>.broadcast();
  Future<void>? _restoreFuture;
  bool _restored = false;
  bool _mutatedBeforeRestore = false;
  int _generation = 0;
  int _nextId = 1;

  Future<void> restore() {
    return _restoreFuture ??= _doRestore(_generation);
  }

  Future<void> _doRestore(int gen) async {
    final store = _localStore;
    if (store == null) {
      if (gen == _generation) _restored = true;
      return;
    }
    Map<String, dynamic>? json;
    try {
      json = await store.readJson(storageKey);
    } catch (_) {
      if (gen == _generation) _restored = true;
      return;
    }
    if (json == null || gen != _generation) {
      if (gen == _generation) _restored = true;
      return;
    }
    List<String> strList(Object? raw) {
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }

    final restoredOpps = <Opportunity>[];
    final rawOpps = json['opportunities'];
    if (rawOpps is List) {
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
        final rawCategory = (item['category'] as String?)?.trim() ?? '';
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        restoredOpps.add(
          Opportunity(
            id: id,
            authorId: (item['authorId'] as String?) ?? '',
            authorName: (item['authorName'] as String?) ?? 'NEXORA Member',
            kind: kind,
            category: rawCategory.isEmpty ? defaultCategory : rawCategory,
            title: title,
            description: (item['description'] as String?) ?? '',
            tags: strList(item['tags']),
            visibleNearby: (item['visibleNearby'] as bool?) ?? true,
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
          ),
        );
      }
    }

    if (_mutatedBeforeRestore) {
      final existingIds = _opportunities.map((o) => o.id).toSet();
      for (final opp in restoredOpps) {
        if (!existingIds.contains(opp.id) &&
            !_deletedDuringRaceIds.contains(opp.id)) {
          _opportunities.add(opp);
        }
      }
    } else if (rawOpps is List) {
      _opportunities
        ..clear()
        ..addAll(restoredOpps);
    }

    _recomputeNextId();

    final validIds = _opportunities.map((o) => o.id).toSet();
    final restoredInterests =
        strList(json['expressedInterestIds']).where(validIds.contains);
    final restoredSaved =
        strList(json['savedOpportunityIds']).where(validIds.contains);
    final restoredSwaps = strList(json['requestedSwapPeerIds']);

    if (_mutatedBeforeRestore) {
      for (final id in restoredInterests) {
        if (!_removedInterestIds.contains(id)) {
          _expressedInterestIds.add(id);
        }
      }
      for (final id in restoredSaved) {
        if (!_removedSavedIds.contains(id)) {
          _savedOpportunityIds.add(id);
        }
      }
      _requestedSwapPeerIds.addAll(restoredSwaps);
      if (_teachingSkills.isEmpty) {
        _teachingSkills = _normalizeList(strList(json['teachingSkills']));
      }
      if (_learningSkills.isEmpty) {
        _learningSkills = _normalizeList(strList(json['learningSkills']));
      }
    } else {
      _expressedInterestIds
        ..clear()
        ..addAll(restoredInterests);
      _savedOpportunityIds
        ..clear()
        ..addAll(restoredSaved);
      _requestedSwapPeerIds
        ..clear()
        ..addAll(restoredSwaps);
      _teachingSkills = _normalizeList(strList(json['teachingSkills']));
      _learningSkills = _normalizeList(strList(json['learningSkills']));
    }

    final rawPeers = json['peerProfiles'];
    if (rawPeers is List) {
      final restoredPeers = <SkillExchangeProfile>[];
      for (final item in rawPeers) {
        if (item is! Map) continue;
        final userId = (item['userId'] as String?)?.trim() ?? '';
        final displayName = (item['displayName'] as String?)?.trim() ?? '';
        if (userId.isEmpty || displayName.isEmpty) continue;
        restoredPeers.add(
          SkillExchangeProfile(
            userId: userId,
            displayName: displayName,
            headline: (item['headline'] as String?) ?? '',
            canTeach: _normalizeList(strList(item['canTeach'])),
            wantToLearn: _normalizeList(strList(item['wantToLearn'])),
          ),
        );
      }
      if (_mutatedBeforeRestore) {
        final existingPeerIds = _peerProfiles.map((p) => p.userId).toSet();
        for (final peer in restoredPeers) {
          if (existingPeerIds.add(peer.userId)) {
            _peerProfiles.add(peer);
          }
        }
      } else {
        _peerProfiles
          ..clear()
          ..addAll(restoredPeers);
      }
    }

    _restored = true;
    _emitChange();
  }

  void _recomputeNextId() {
    var maxId = 0;
    final pattern = RegExp(r'^opp-(\d+)$');
    for (final opp in _opportunities) {
      final match = pattern.firstMatch(opp.id);
      if (match != null) {
        final parsed = int.tryParse(match.group(1)!) ?? 0;
        if (parsed > maxId) maxId = parsed;
      }
    }
    if (maxId >= _nextId) _nextId = maxId + 1;
  }

  Future<void> _persist() async {
    final store = _localStore;
    if (store == null) return;
    try {
      await store.writeJson(storageKey, {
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
        'peerProfiles': _peerProfiles
            .map(
              (p) => {
                'userId': p.userId,
                'displayName': p.displayName,
                'headline': p.headline,
                'canTeach': p.canTeach,
                'wantToLearn': p.wantToLearn,
              },
            )
            .toList(),
      });
    } catch (_) {
      // Best-effort offline cache write.
    }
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

  static List<String> _validateTags(List<String> rawTags) {
    final tags = _normalizeList(rawTags);
    if (tags.length > maxTags) {
      throw const ExploreFailure('Add at most $maxTags tags.');
    }
    for (final tag in tags) {
      if (tag.length > maxTagLength) {
        throw const ExploreFailure(
          'Keep each tag under $maxTagLength characters.',
        );
      }
    }
    return tags;
  }

  static void _validateFields({
    required String title,
    required String description,
    required String category,
  }) {
    if (title.length < 3 || title.length > 120) {
      throw const ExploreFailure('Title must be between 3 and 120 characters.');
    }
    if (description.length < 10 || description.length > 2000) {
      throw const ExploreFailure(
        'Description must be between 10 and 2000 characters.',
      );
    }
    if (category.isEmpty) {
      throw const ExploreFailure('Select a category.');
    }
  }

  void _markMutated() {
    if (!_restored) _mutatedBeforeRestore = true;
  }

  void _emitChange() {
    if (!_changesController.isClosed) _changesController.add(null);
  }

  void _notify() {
    _persist();
    _emitChange();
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
  Set<String> get radarPeerIds => _peerProfiles.map((p) => p.userId).toSet();

  @override
  Stream<void> get changes => _changesController.stream;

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
    final cleanAuthorId = authorId.trim();
    if (cleanAuthorId.isEmpty) {
      throw const ExploreFailure('Author ID is required.');
    }
    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    final cleanCategory = category.trim();
    _validateFields(
      title: cleanTitle,
      description: cleanDescription,
      category: cleanCategory,
    );
    final cleanTags = _validateTags(tags);

    _markMutated();
    final opportunity = Opportunity(
      id: 'opp-${_nextId++}',
      authorId: cleanAuthorId,
      authorName:
          authorName.trim().isEmpty ? 'NEXORA Member' : authorName.trim(),
      kind: kind,
      category: cleanCategory,
      title: cleanTitle,
      description: cleanDescription,
      tags: cleanTags,
      visibleNearby: visibleNearby,
      createdAt: DateTime.now().toUtc(),
    );
    _opportunities.add(opportunity);
    _notify();
    _remoteSync?.createOpportunity(
      authorId: cleanAuthorId,
      kind: kind,
      category: cleanCategory,
      title: cleanTitle,
      description: cleanDescription,
      tags: cleanTags,
      visibleNearby: visibleNearby,
    );
    return opportunity;
  }

  @override
  Future<Opportunity> updateOpportunity({
    required String opportunityId,
    required OpportunityKind kind,
    required String category,
    required String title,
    required String description,
    required List<String> tags,
    required bool visibleNearby,
    String? currentUserId,
  }) async {
    final index = _opportunities.indexWhere((o) => o.id == opportunityId);
    if (index == -1) throw const ExploreFailure('Opportunity not found.');
    final existing = _opportunities[index];
    if (currentUserId != null && existing.authorId != currentUserId) {
      throw const ExploreFailure('You can only edit your own opportunity.');
    }
    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    final cleanCategory = category.trim();
    _validateFields(
      title: cleanTitle,
      description: cleanDescription,
      category: cleanCategory,
    );
    final cleanTags = _validateTags(tags);

    _markMutated();
    final updated = existing.copyWith(
      kind: kind,
      category: cleanCategory,
      title: cleanTitle,
      description: cleanDescription,
      tags: cleanTags,
      visibleNearby: visibleNearby,
    );
    _opportunities[index] = updated;
    _notify();
    return updated;
  }

  @override
  Future<void> deleteOpportunity(
    String opportunityId, {
    String? currentUserId,
  }) async {
    final index = _opportunities.indexWhere((o) => o.id == opportunityId);
    if (index == -1) throw const ExploreFailure('Opportunity not found.');
    final existing = _opportunities[index];
    if (currentUserId != null && existing.authorId != currentUserId) {
      throw const ExploreFailure('You can only delete your own opportunity.');
    }
    _markMutated();
    if (!_restored) _deletedDuringRaceIds.add(opportunityId);
    _opportunities.removeAt(index);
    _expressedInterestIds.remove(opportunityId);
    _savedOpportunityIds.remove(opportunityId);
    _notify();
    _remoteSync?.deleteOpportunity(opportunityId);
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

    _markMutated();
    final added = !_expressedInterestIds.remove(opportunityId);
    if (added) {
      _expressedInterestIds.add(opportunityId);
      _removedInterestIds.remove(opportunityId);
    } else if (!_restored) {
      _removedInterestIds.add(opportunityId);
    }
    _notify();
    _remoteSync?.setInterest(
      currentUserId: currentUserId,
      opportunityId: opportunityId,
      interested: added,
    );
  }

  @override
  Future<void> toggleSaved(String opportunityId) async {
    final exists = _opportunities.any((o) => o.id == opportunityId);
    if (!exists) throw const ExploreFailure('Opportunity not found.');

    _markMutated();
    if (!_savedOpportunityIds.remove(opportunityId)) {
      _savedOpportunityIds.add(opportunityId);
      _removedSavedIds.remove(opportunityId);
    } else if (!_restored) {
      _removedSavedIds.add(opportunityId);
    }
    _notify();
  }

  @override
  Future<void> updateMySkills({
    required List<String> canTeach,
    required List<String> wantToLearn,
  }) async {
    _markMutated();
    _teachingSkills = _normalizeList(canTeach);
    _learningSkills = _normalizeList(wantToLearn);
    _notify();
  }

  @override
  void syncPeerProfiles(List<SkillExchangeProfile> peers) {
    if (peers.isEmpty && (!_restored || _peerProfiles.isEmpty)) return;
    final seen = <String>{};
    _peerProfiles.clear();
    for (final peer in peers) {
      final id = peer.userId.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      _peerProfiles.add(peer);
    }
    _markMutated();
    _notify();
  }

  @override
  List<SkillMatch> findComplementaryMatches({String? excludeUserId}) {
    final myTeachLower = _teachingSkills.map((s) => s.toLowerCase()).toSet();
    final myLearnLower = _learningSkills.map((s) => s.toLowerCase()).toSet();

    final matches = <SkillMatch>[];
    for (final peer in _peerProfiles) {
      if (excludeUserId != null && peer.userId == excludeUserId) continue;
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
    final cleanId = peerUserId.trim();
    if (cleanId.isEmpty) {
      throw const ExploreFailure('Invalid peer.');
    }
    final exists = _peerProfiles.any((p) => p.userId == cleanId);
    if (!exists) {
      throw const ExploreFailure('Peer not found.');
    }
    if (_requestedSwapPeerIds.contains(cleanId)) return;
    _markMutated();
    _requestedSwapPeerIds.add(cleanId);
    _notify();
  }

  @override
  Future<void> withdrawSkillSwap(String peerUserId) async {
    final cleanId = peerUserId.trim();
    if (cleanId.isEmpty) return;
    _markMutated();
    if (_requestedSwapPeerIds.remove(cleanId)) {
      _notify();
    }
  }

  @override
  Future<void> reset({bool clearStorage = true}) async {
    _generation++;
    _restoreFuture = null;
    _restored = true;
    _mutatedBeforeRestore = false;
    _deletedDuringRaceIds.clear();
    _removedSavedIds.clear();
    _removedInterestIds.clear();
    _opportunities.clear();
    _peerProfiles.clear();
    _expressedInterestIds.clear();
    _savedOpportunityIds.clear();
    _requestedSwapPeerIds.clear();
    _teachingSkills = [];
    _learningSkills = [];
    _nextId = 1;
    if (clearStorage) {
      try {
        await _localStore?.delete(storageKey);
      } catch (_) {
        // Best-effort local storage cleanup.
      }
    }
    _emitChange();
  }

  @override
  void dispose() {
    _changesController.close();
  }
}
