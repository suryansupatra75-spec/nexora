import '../../../core/storage/offline_bundle.dart';
import 'dart:async';

import 'package:uuid/uuid.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../../../core/storage/local_store.dart';
import '../../../core/supabase/supabase_network_sync.dart';
import '../domain/network_models.dart';

/// Deterministic in-memory NetworkRepository for offline preview mode and tests.
/// Optionally persists state locally via [LocalStore] (`network_state`).
/// Enforces the exact same authorization invariants as Supabase RLS policies.
class InMemoryNetworkRepository implements NetworkRepository {
  InMemoryNetworkRepository({
    List<ConnectionMember>? initialMembers,
    List<DirectMessage>? initialMessages,
    LocalStore? localStore,
    SupabaseNetworkSync? remoteSync,
    String? Function()? remoteUserIdProvider,
  })  : _members = List<ConnectionMember>.from(initialMembers ?? const []),
        _messages = List<DirectMessage>.from(initialMessages ?? const []),
        _localStore = localStore,
        _remoteSync = remoteSync,
        _remoteUserIdProvider = remoteUserIdProvider;

  static const String storageKey = 'network_state';

  final LocalStore? _localStore;
  final SupabaseNetworkSync? _remoteSync;
  final String? Function()? _remoteUserIdProvider;
  RealtimeChannel? _messagesChannel;

  String? get _remoteUid => _remoteUserIdProvider?.call();

  Future<void> hydrateRemote() async {
    final sync = _remoteSync;
    final uid = _remoteUid;
    if (sync == null || uid == null) {
      return;
    }
    final generation = _generation;
    await restore();
    if (generation != _generation || uid != _remoteUid) {
      return;
    }
    _ensureRealtimeMessages(sync, uid);
    var changed = false;
    final remote = await sync.fetchConnections(uid);
    if (uid != _remoteUid || generation != _generation) {
      return;
    }
    for (final member in remote) {
      if (_blockedIds.contains(member.id)) continue;
      if (member.status != ConnectionStatus.accepted &&
          statusForMember(member.id) == ConnectionStatus.accepted) {
        await OfflineVault.purge(OfflineVault.prefix(uid, member.id));
        if (uid != _remoteUid || generation != _generation) return;
      }
      final index = _members.indexWhere((m) => m.id == member.id);
      if (index >= 0) {
        final old = _members[index];
        if (old.status != ConnectionStatus.pending &&
            member.status == ConnectionStatus.pending) continue;
        _members[index] = member.copyWith(
          ephemeralId: old.ephemeralId,
          avatarUrl: old.avatarUrl?.startsWith('/') == true &&
                  old.ephemeralId.isNotEmpty
              ? old.avatarUrl
              : member.avatarUrl ?? old.avatarUrl,
          bio: old.bio,
        );
      } else {
        _members.add(member);
      }
      changed = true;
    }
    final remoteMessages = await sync.fetchMessagesForUser(uid);
    if (uid != _remoteUid || generation != _generation) {
      return;
    }
    for (final msg in remoteMessages) {
      if (_blockedIds.contains(msg.senderId) ||
          _blockedIds.contains(msg.recipientId)) {
        continue;
      }
      final existing = _messages.indexWhere((m) => m.id == msg.id);
      if (existing >= 0) {
        final local = _messages[existing];
        if (msg.senderId == uid &&
            local.senderId == uid &&
            local.body == msg.body &&
            local.delivery != 'delivered_online') {
          _messages[existing] = local.copyWith(delivery: 'delivered_online');
          changed = true;
        }
        continue;
      }
      _messages.add(msg);
      changed = true;
    }
    if (changed) _notify();
  }

  void _ensureRealtimeMessages(SupabaseNetworkSync sync, String uid) {
    if (_messagesChannel != null) {
      return;
    }
    final generation = _generation;
    _messagesChannel = sync.subscribeIncomingMessages(
      currentUserId: uid,
      onMessage: (message) {
        if (generation != _generation ||
            uid != _remoteUid ||
            message.recipientId != uid) {
          return;
        }
        _handleRealtimeMessage(message);
      },
    );
  }

  void _handleRealtimeMessage(DirectMessage msg) {
    if (_blockedIds.contains(msg.senderId)) {
      return;
    }
    if (_messages.any((m) => m.id == msg.id)) return;
    _messages.add(msg);
    final sender = memberById(msg.senderId);
    final name = sender?.displayName ?? 'NEXORA Member';
    _addNotification(
      NetworkNotificationKind.message,
      'Message from $name',
      msg.body.startsWith('nxfile:') ? 'Sent an attachment' : msg.body,
      memberId: msg.senderId,
    );
    _notify();
  }

  final List<ConnectionMember> _members;
  final List<DirectMessage> _messages;
  final Set<String> _blockedIds = {};
  final Map<String, String> _blockedNames = {};
  final List<SafetyReport> _reports = [];
  final List<NetworkNotification> _notifications = [];
  final Set<String> _removedMembersDuringRace = {};
  final Set<String> _unblockedDuringRace = {};
  // Only user-driven pending -> accepted transitions start a nearby transfer.
  // Hydration, ordinary re-scans and duplicate replies must never trigger one.
  final _handshakes = StreamController<ConnectionMember>.broadcast();
  Stream<ConnectionMember> get handshakes => _handshakes.stream;
  void _handshake(ConnectionMember peer) {
    if (peer.ephemeralId.isNotEmpty && !_handshakes.isClosed) {
      _handshakes.add(peer);
    }
  }

  final _changesController = StreamController<void>.broadcast();
  Future<void>? _restoreFuture;
  bool _restored = false;
  bool _mutatedBeforeRestore = false;
  int _generation = 0;
  int _nextMessageId = 1;
  int _nextNotificationId = 1;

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
    final restoredBlocked = <String>{};
    final rawBlocked = json['blockedIds'];
    if (rawBlocked is List) {
      restoredBlocked.addAll(
        rawBlocked.map((e) => e.toString()).where((e) => e.isNotEmpty),
      );
    }
    if (_mutatedBeforeRestore) {
      for (final id in restoredBlocked) {
        if (!_unblockedDuringRace.contains(id)) {
          _blockedIds.add(id);
        }
      }
    } else if (rawBlocked is List) {
      _blockedIds
        ..clear()
        ..addAll(restoredBlocked);
    }

    final rawBlockedNames = json['blockedNames'];
    if (rawBlockedNames is Map) {
      if (!_mutatedBeforeRestore) {
        _blockedNames.clear();
      }
      for (final entry in rawBlockedNames.entries) {
        final key = entry.key.toString().trim();
        final value = entry.value.toString().trim();
        if (key.isEmpty || value.isEmpty) continue;
        if (_mutatedBeforeRestore) {
          if (_blockedIds.contains(key) && !_blockedNames.containsKey(key)) {
            _blockedNames[key] = value;
          }
        } else {
          _blockedNames[key] = value;
        }
      }
    }

    final rawMembers = json['members'];
    if (rawMembers is List) {
      final restoredMembers = <ConnectionMember>[];
      for (final item in rawMembers) {
        if (item is! Map) continue;
        final id = (item['id'] as String?)?.trim() ?? '';
        final name = (item['displayName'] as String?)?.trim() ?? '';
        if (id.isEmpty || name.isEmpty) continue;
        final statusName = (item['status'] as String?) ?? 'pending';
        final status = ConnectionStatus.values.firstWhere(
          (s) => s.name == statusName,
          orElse: () => ConnectionStatus.pending,
        );
        final rawAvatar = (item['avatarUrl'] as String?)?.trim() ?? '';
        restoredMembers.add(
          ConnectionMember(
            id: id,
            displayName: name,
            headline: (item['headline'] as String?) ?? '',
            sharedInterest: (item['sharedInterest'] as String?) ?? '',
            avatarUrl: rawAvatar.isEmpty ? null : rawAvatar,
            ephemeralId: (item['ephemeralId'] as String?) ?? '',
            status: status,
            isIncoming: (item['isIncoming'] as bool?) ?? true,
            bio: (item['bio'] as String?) ?? '',
            handle: (item['handle'] as String?) ?? '',
            skills: _stringList(item['skills']),
            interests: _stringList(item['interests']),
          ),
        );
      }
      if (_mutatedBeforeRestore) {
        final existingIds = _members.map((m) => m.id).toSet();
        for (final m in restoredMembers) {
          if (!existingIds.contains(m.id) &&
              !_removedMembersDuringRace.contains(m.id) &&
              !_blockedIds.contains(m.id)) {
            _members.add(m);
          }
        }
      } else {
        _members
          ..clear()
          ..addAll(restoredMembers);
      }
    }
    final rawMessages = json['messages'];
    if (rawMessages is List) {
      final restoredMessages = <DirectMessage>[];
      for (final item in rawMessages) {
        if (item is! Map) continue;
        final id = (item['id'] as String?)?.trim() ?? '';
        final senderId = (item['senderId'] as String?)?.trim() ?? '';
        final recipientId = (item['recipientId'] as String?)?.trim() ?? '';
        final body = (item['body'] as String?) ?? '';
        if (id.isEmpty || senderId.isEmpty || recipientId.isEmpty) continue;
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        restoredMessages.add(
          DirectMessage(
            id: id,
            senderId: senderId,
            recipientId: recipientId,
            body: body,
            delivery: item['delivery'] is String ? item['delivery'] : '',
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
            isRead: (item['isRead'] as bool?) ?? false,
          ),
        );
      }
      if (_mutatedBeforeRestore) {
        final existingMsgIds = _messages.map((m) => m.id).toSet();
        for (final msg in restoredMessages) {
          if (existingMsgIds.contains(msg.id)) continue;
          if (_blockedIds.contains(msg.senderId) ||
              _blockedIds.contains(msg.recipientId)) {
            continue;
          }
          _messages.add(msg);
        }
      } else {
        _messages
          ..clear()
          ..addAll(restoredMessages);
      }
      final nextMsg = _nextNumericId(_messages.map((m) => m.id), 'msg-');
      if (nextMsg > _nextMessageId) _nextMessageId = nextMsg;
    }
    final rawReports = json['reports'];
    if (rawReports is List) {
      final restoredReports = <SafetyReport>[];
      for (final item in rawReports) {
        if (item is! Map) continue;
        final reportedId = (item['reportedUserId'] as String?)?.trim() ?? '';
        final reason = (item['reason'] as String?)?.trim() ?? '';
        if (reportedId.isEmpty || reason.isEmpty) continue;
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        restoredReports.add(
          SafetyReport(
            reportedUserId: reportedId,
            reason: reason,
            details: (item['details'] as String?) ?? '',
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
          ),
        );
      }
      if (_mutatedBeforeRestore) {
        _reports.addAll(restoredReports);
      } else {
        _reports
          ..clear()
          ..addAll(restoredReports);
      }
    }
    final rawNotes = json['notifications'];
    if (rawNotes is List) {
      final restoredNotes = <NetworkNotification>[];
      for (final item in rawNotes) {
        if (item is! Map) continue;
        final id = (item['id'] as String?)?.trim() ?? '';
        final title = (item['title'] as String?)?.trim() ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final kindName = (item['kind'] as String?) ?? 'connectionRequest';
        final kind = NetworkNotificationKind.values.firstWhere(
          (k) => k.name == kindName,
          orElse: () => NetworkNotificationKind.connectionRequest,
        );
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        restoredNotes.add(
          NetworkNotification(
            id: id,
            kind: kind,
            title: title,
            body: (item['body'] as String?) ?? '',
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
            memberId: (item['memberId'] as String?) ?? '',
            isRead: (item['isRead'] as bool?) ?? false,
          ),
        );
      }
      if (_mutatedBeforeRestore) {
        final existingNoteIds = _notifications.map((n) => n.id).toSet();
        for (final note in restoredNotes) {
          if (existingNoteIds.contains(note.id)) continue;
          if (note.memberId.isNotEmpty && _blockedIds.contains(note.memberId)) {
            continue;
          }
          _notifications.add(note);
        }
      } else {
        _notifications
          ..clear()
          ..addAll(restoredNotes);
      }
      final nextNote =
          _nextNumericId(_notifications.map((n) => n.id), 'notif-');
      if (nextNote > _nextNotificationId) _nextNotificationId = nextNote;
    }
    _notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _restored = true;
    if (!_changesController.isClosed) _changesController.add(null);
  }

  Future<void> _persist() async {
    final store = _localStore;
    if (store == null) {
      return;
    }
    try {
      await store.writeJson(storageKey, {
        'members': _members
            .map(
              (m) => {
                'id': m.id,
                'displayName': m.displayName,
                'headline': m.headline,
                'sharedInterest': m.sharedInterest,
                'avatarUrl': m.avatarUrl ?? '',
                'ephemeralId': m.ephemeralId,
                'status': m.status.name,
                'isIncoming': m.isIncoming,
                'bio': m.bio,
                'handle': m.handle,
                'skills': m.skills,
                'interests': m.interests,
              },
            )
            .toList(),
        'messages': _messages
            .map(
              (m) => {
                'id': m.id,
                'senderId': m.senderId,
                'recipientId': m.recipientId,
                'body': m.body,
                'delivery': m.delivery,
                'createdAtIso': m.createdAt.toUtc().toIso8601String(),
                'isRead': m.isRead,
              },
            )
            .toList(),
        'blockedIds': _blockedIds.toList(),
        'blockedNames': _blockedNames,
        'reports': _reports
            .map(
              (r) => {
                'reportedUserId': r.reportedUserId,
                'reason': r.reason,
                'details': r.details,
                'createdAtIso': r.createdAt.toUtc().toIso8601String(),
              },
            )
            .toList(),
        'notifications': _notifications
            .take(50)
            .map(
              (n) => {
                'id': n.id,
                'kind': n.kind.name,
                'title': n.title,
                'body': n.body,
                'createdAtIso': n.createdAt.toUtc().toIso8601String(),
                'memberId': n.memberId,
                'isRead': n.isRead,
              },
            )
            .toList(),
      });
    } catch (_) {
      // Best-effort offline cache write.
    }
  }

  static String _pick(String primary, String fallback) =>
      primary.isNotEmpty ? primary : fallback;

  static List<String> _stringList(Object? raw) {
    if (raw is! List) {
      return const [];
    }
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }

  static int _nextNumericId(Iterable<String> ids, String prefix) {
    var maxId = 0;
    for (final id in ids) {
      if (!id.startsWith(prefix)) continue;
      final parsed = int.tryParse(id.substring(prefix.length));
      if (parsed != null && parsed > maxId) {
        maxId = parsed;
      }
    }
    return maxId + 1;
  }

  void _addNotification(
    NetworkNotificationKind kind,
    String title,
    String b, {
    String memberId = '',
  }) {
    _notifications.insert(
      0,
      NetworkNotification(
        id: 'notif-${_nextNotificationId++}',
        kind: kind,
        title: title,
        body: b,
        createdAt: DateTime.now().toUtc(),
        memberId: memberId,
      ),
    );
  }

  @override
  List<ConnectionMember> get pendingRequests => _members
      .where(
        (m) =>
            m.status == ConnectionStatus.pending && !_blockedIds.contains(m.id),
      )
      .toList(growable: false);

  @override
  List<ConnectionMember> get acceptedConnections => _members
      .where(
        (m) =>
            m.status == ConnectionStatus.accepted &&
            !_blockedIds.contains(m.id),
      )
      .toList(growable: false);

  @override
  Set<String> get blockedUserIds => Set.unmodifiable(_blockedIds);

  @override
  Map<String, String> get blockedMemberNames => Map.unmodifiable(_blockedNames);

  @override
  List<SafetyReport> get reports => List.unmodifiable(_reports);

  @override
  List<NetworkNotification> get notifications =>
      List.unmodifiable(_notifications);

  @override
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  @override
  int get totalUnreadMessages {
    var total = 0;
    for (final member in acceptedConnections) {
      total += unreadCountFrom(member.id);
    }
    return total;
  }

  @override
  Stream<void> get changes => _changesController.stream;

  void _markMutated() {
    if (!_restored) _mutatedBeforeRestore = true;
  }

  void _notify() {
    _markMutated();
    _persist();
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  @override
  Future<void> sendConnectionRequest(ConnectionMember member) async {
    if (_blockedIds.contains(member.id)) {
      throw const NetworkFailure('Cannot connect with a blocked user.');
    }
    final existingIdx = _members.indexWhere((m) => m.id == member.id);
    if (existingIdx != -1) {
      final existing = _members[existingIdx];
      // If the peer already sent an incoming request, mutual tap accepts it!
      if (existing.status == ConnectionStatus.pending && existing.isIncoming) {
        _members[existingIdx] = existing.copyWith(
          status: ConnectionStatus.accepted,
          avatarUrl: member.avatarUrl ?? existing.avatarUrl,
          ephemeralId: _pick(member.ephemeralId, existing.ephemeralId),
        );
        _addNotification(
          NetworkNotificationKind.connectionAccepted,
          'You and ${existing.displayName} connected',
          'Mutual connection confirmed nearby.',
          memberId: existing.id,
        );
        _handshake(_members[existingIdx]);
        _notify();
        final uid = _remoteUid;
        if (uid != null) {
          _remoteSync?.respondToRequest(
            currentUserId: uid,
            requesterId: existing.id,
            accept: true,
          );
        }
      }
      return;
    }
    final uid = _remoteUid;
    if (uid != null) {
      _remoteSync?.sendConnectionRequest(
        requesterId: uid,
        addresseeId: member.id,
      );
    }
    _members.add(
      ConnectionMember(
        id: member.id,
        displayName: member.displayName,
        headline: member.headline,
        sharedInterest: member.sharedInterest,
        avatarUrl: member.avatarUrl,
        ephemeralId: member.ephemeralId,
        status: ConnectionStatus.pending,
        isIncoming: false,
        bio: member.bio,
        handle: member.handle,
        skills: member.skills,
        interests: member.interests,
      ),
    );
    _notify();
  }

  @override
  Future<ConnectionStatus> receiveIncomingRequest(
    ConnectionMember member,
  ) async {
    if (_blockedIds.contains(member.id)) {
      return ConnectionStatus.rejected;
    }
    final idx = _members.indexWhere((m) => m.id == member.id);
    if (idx != -1) {
      final existing = _members[idx];
      if (existing.status == ConnectionStatus.accepted) {
        return ConnectionStatus.accepted;
      }
      // Two-sided connect: auto-accept when we already sent outgoing pending!
      if (existing.status == ConnectionStatus.pending && !existing.isIncoming) {
        _members[idx] = existing.copyWith(
          status: ConnectionStatus.accepted,
          headline: _pick(member.headline, existing.headline),
          avatarUrl: member.avatarUrl ?? existing.avatarUrl,
          ephemeralId: _pick(member.ephemeralId, existing.ephemeralId),
        );
        _addNotification(
          NetworkNotificationKind.connectionAccepted,
          'You and ${member.displayName} connected',
          'Both sides tapped Connect nearby.',
          memberId: member.id,
        );
        _handshake(_members[idx]);
        _notify();
        return ConnectionStatus.accepted;
      }
      _members[idx] = existing.copyWith(
        ephemeralId: _pick(member.ephemeralId, existing.ephemeralId),
        avatarUrl: member.avatarUrl ?? existing.avatarUrl,
      );
      _notify();
      return existing.status;
    }
    _members.add(
      ConnectionMember(
        id: member.id,
        displayName: member.displayName,
        headline: member.headline,
        sharedInterest: member.sharedInterest,
        avatarUrl: member.avatarUrl,
        ephemeralId: member.ephemeralId,
        status: ConnectionStatus.pending,
        isIncoming: true,
        bio: member.bio,
        handle: member.handle,
        skills: member.skills,
        interests: member.interests,
      ),
    );
    _addNotification(
      NetworkNotificationKind.connectionRequest,
      '${member.displayName} wants to connect',
      _pick(member.headline, 'Open Network to accept or decline.'),
      memberId: member.id,
    );
    _notify();
    return ConnectionStatus.pending;
  }

  @override
  Future<void> receiveRequestAccepted(
    String memberId, {
    String displayName = '',
    String headline = '',
    String? avatarUrl,
    String ephemeralId = '',
  }) async {
    if (_blockedIds.contains(memberId)) {
      return;
    }
    final idx = _members.indexWhere((m) => m.id == memberId);
    final label = displayName.trim().isNotEmpty ? displayName.trim() : 'Member';
    // A reply is meaningful only for a request we actually sent.
    if (idx == -1) return;
    final existing = _members[idx];
    if (existing.status != ConnectionStatus.pending || existing.isIncoming) {
      return;
    }
    _members[idx] = existing.copyWith(
      status: ConnectionStatus.accepted,
      headline: _pick(headline, existing.headline),
      avatarUrl: avatarUrl ?? existing.avatarUrl,
      ephemeralId: _pick(ephemeralId, existing.ephemeralId),
    );
    _addNotification(
      NetworkNotificationKind.connectionAccepted,
      '$label accepted your request',
      'You can now connect in Network.',
      memberId: memberId,
    );
    _handshake(_members[idx]);
    _notify();
  }

  @override
  Future<void> receiveRequestDeclined(String memberId) async {
    final idx = _members.indexWhere((m) => m.id == memberId);
    if (idx == -1 ||
        _members[idx].status != ConnectionStatus.pending ||
        _members[idx].isIncoming) {
      return;
    }
    final name = _members[idx].displayName;
    _members[idx] = _members[idx].copyWith(status: ConnectionStatus.rejected);
    _addNotification(
      NetworkNotificationKind.connectionDeclined,
      '$name declined your request',
      'Your connection request was declined.',
      memberId: memberId,
    );
    _notify();
  }

  @override
  ConnectionStatus? statusForMember(String memberId) {
    final match = _members.cast<ConnectionMember?>().firstWhere(
          (m) => m?.id == memberId,
          orElse: () => null,
        );
    return match?.status;
  }

  @override
  ConnectionMember? memberById(String memberId) {
    return _members.cast<ConnectionMember?>().firstWhere(
          (m) => m?.id == memberId,
          orElse: () => null,
        );
  }

  @override
  Future<void> acceptRequest(String memberId) async {
    if (_blockedIds.contains(memberId)) {
      throw const NetworkFailure(
        'Cannot accept a request from a blocked user.',
      );
    }
    final index = _members.indexWhere((m) => m.id == memberId);
    if (index == -1) {
      throw const NetworkFailure('Connection request not found.');
    }
    final member = _members[index];
    if (member.status != ConnectionStatus.pending || !member.isIncoming) {
      throw const NetworkFailure(
        'Only incoming pending requests can be accepted.',
      );
    }
    _members[index] = member.copyWith(status: ConnectionStatus.accepted);
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (n.memberId == memberId &&
          n.kind == NetworkNotificationKind.connectionRequest &&
          !n.isRead) {
        _notifications[i] = n.copyWith(isRead: true);
      }
    }
    _addNotification(
      NetworkNotificationKind.connectionAccepted,
      'You and ${member.displayName} connected',
      'Tap to view profile or start chatting.',
      memberId: memberId,
    );
    _handshake(_members[index]);
    _notify();
    final uid = _remoteUid;
    if (uid != null) {
      _remoteSync?.respondToRequest(
        currentUserId: uid,
        requesterId: memberId,
        accept: true,
      );
    }
  }

  @override
  Future<void> declineRequest(String memberId) async {
    final index = _members.indexWhere((m) => m.id == memberId);
    if (index == -1) {
      throw const NetworkFailure('Connection request not found.');
    }
    final member = _members[index];
    if (member.status != ConnectionStatus.pending || !member.isIncoming) {
      throw const NetworkFailure(
        'Only incoming pending requests can be declined.',
      );
    }
    _members[index] = member.copyWith(status: ConnectionStatus.rejected);
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (n.memberId == memberId &&
          n.kind == NetworkNotificationKind.connectionRequest &&
          !n.isRead) {
        _notifications[i] = n.copyWith(isRead: true);
      }
    }
    _notify();
    final uid = _remoteUid;
    if (uid != null) {
      _remoteSync?.respondToRequest(
        currentUserId: uid,
        requesterId: memberId,
        accept: false,
      );
    }
  }

  @override
  Future<void> blockUser(String memberId) async {
    final cleanId = memberId.trim();
    if (cleanId.isEmpty) {
      throw const NetworkFailure('Invalid member ID.');
    }
    final existing = memberById(cleanId);
    if (existing != null && existing.displayName.trim().isNotEmpty) {
      _blockedNames[cleanId] = existing.displayName.trim();
    }
    _blockedIds.add(cleanId);
    if (!_restored) {
      _removedMembersDuringRace.add(cleanId);
      _unblockedDuringRace.remove(cleanId);
    }
    _members.removeWhere((m) => m.id == cleanId);
    _messages.removeWhere(
      (m) => m.senderId == cleanId || m.recipientId == cleanId,
    );
    _notifications.removeWhere((n) => n.memberId == cleanId);
    _notify();
    final uid = _remoteUid;
    if (uid != null) {
      _remoteSync?.blockUser(blockerId: uid, blockedId: cleanId);
      await OfflineVault.purge(OfflineVault.prefix(uid, cleanId));
    }
  }

  @override
  Future<void> unblockUser(String memberId) async {
    final cleanId = memberId.trim();
    if (!_restored) {
      _unblockedDuringRace.add(cleanId);
    }
    final removedId = _blockedIds.remove(cleanId);
    final removedName = _blockedNames.remove(cleanId) != null;
    if (removedId || removedName) {
      _notify();
      final uid = _remoteUid;
      if (uid != null) {
        _remoteSync?.unblockUser(blockerId: uid, blockedId: cleanId);
      }
    }
  }

  @override
  Future<void> reset() async {
    _generation++;
    _remoteSync?.unsubscribeChannel(_messagesChannel);
    _messagesChannel = null;
    _restoreFuture = null;
    _restored = true;
    _mutatedBeforeRestore = false;
    _removedMembersDuringRace.clear();
    _unblockedDuringRace.clear();
    _members.clear();
    _messages.clear();
    _blockedIds.clear();
    _blockedNames.clear();
    _reports.clear();
    _notifications.clear();
    _nextMessageId = 1;
    _nextNotificationId = 1;
    final store = _localStore;
    if (store != null) {
      try {
        await store.delete(storageKey);
      } catch (_) {
        // Best-effort local storage cleanup.
      }
    }
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  @override
  Future<void> updateMemberEphemeralId(
    String displayName,
    String ephemeralId,
  ) async {
    final targetName = displayName.trim().toLowerCase();
    final token = ephemeralId.trim().toLowerCase();
    if (targetName.isEmpty || token.isEmpty) {
      return;
    }
    final matchingIndices = <int>[];
    for (var i = 0; i < _members.length; i++) {
      if (_members[i].displayName.trim().toLowerCase() == targetName) {
        matchingIndices.add(i);
      }
    }
    // Skip ambiguous display-name matches to avoid hijacking another peer.
    if (matchingIndices.length != 1) {
      return;
    }
    final idx = matchingIndices.first;
    final m = _members[idx];
    if (m.ephemeralId != token) {
      _members[idx] = m.copyWith(ephemeralId: token);
      _notify();
    }
  }

  /// Syncs richer live BLE preview details (photo, headline, bio, skills)
  /// onto an existing matching member without overwriting non-empty fields.
  void syncMemberPreview({
    required String displayName,
    required String ephemeralId,
    String headline = '',
    String bio = '',
    String handle = '',
    String? avatarUrl,
    List<String> skills = const [],
    List<String> interests = const [],
  }) {
    final targetName = displayName.trim().toLowerCase();
    if (targetName.isEmpty) {
      return;
    }
    final matchingIndices = <int>[];
    for (var i = 0; i < _members.length; i++) {
      if (_members[i].displayName.trim().toLowerCase() == targetName) {
        matchingIndices.add(i);
      }
    }
    if (matchingIndices.length != 1) {
      return;
    }
    final idx = matchingIndices.first;
    final m = _members[idx];
    if (m.handle.isNotEmpty &&
        handle.isNotEmpty &&
        m.handle.toLowerCase() != handle.toLowerCase()) {
      return;
    }
    final nextToken = ephemeralId.trim().toLowerCase();
    final nextAvatar = (avatarUrl != null && avatarUrl.trim().isNotEmpty)
        ? avatarUrl.trim()
        : m.avatarUrl;
    final nextHeadline =
        headline.trim().isNotEmpty ? headline.trim() : m.headline;
    final nextBio = bio.trim().isNotEmpty ? bio.trim() : m.bio;
    final nextHandle = handle.trim().isNotEmpty ? handle.trim() : m.handle;
    final nextSkills = skills.isNotEmpty ? skills : m.skills;
    final nextInterests = interests.isNotEmpty ? interests : m.interests;
    final finalToken = nextToken.isNotEmpty ? nextToken : m.ephemeralId;

    final changed = finalToken != m.ephemeralId ||
        nextAvatar != m.avatarUrl ||
        nextHeadline != m.headline ||
        nextBio != m.bio ||
        nextHandle != m.handle ||
        !_listsEqual(nextSkills, m.skills) ||
        !_listsEqual(nextInterests, m.interests);
    if (!changed) {
      return;
    }

    _members[idx] = m.copyWith(
      ephemeralId: finalToken,
      avatarUrl: nextAvatar,
      headline: nextHeadline,
      bio: nextBio,
      handle: nextHandle,
      skills: nextSkills,
      interests: nextInterests,
    );
    _notify();
  }

  bool _listsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<void> receiveIncomingMessage({
    String? messageId,
    required String memberId,
    required String displayName,
    required String body,
    String headline = '',
    String handle = '',
    String? avatarUrl,
  }) async {
    if (_blockedIds.contains(memberId)) {
      return;
    }
    final trimmed = body.trim();
    if (trimmed.isEmpty || trimmed.length > 2000) {
      return;
    }
    if (messageId != null && _messages.any((m) => m.id == messageId)) {
      return;
    }
    var idx = _members.indexWhere(
      (m) => m.id == memberId && m.status == ConnectionStatus.accepted,
    );
    // A lost acceptance can be repaired for the exact outgoing peer only.
    if (idx == -1) {
      final outIdx = _members.indexWhere(
        (m) =>
            m.id == memberId &&
            m.status == ConnectionStatus.pending &&
            !m.isIncoming,
      );
      if (outIdx != -1) {
        _members[outIdx] = _members[outIdx].copyWith(
          status: ConnectionStatus.accepted,
        );
        idx = outIdx;
      }
    }
    if (idx == -1) {
      return;
    }
    final existing = _members[idx];
    final effectiveSenderId = existing.id;
    final cleanHeadline = headline.trim();
    final cleanHandle = handle.trim();
    final cleanAvatar = (avatarUrl ?? '').trim();
    if (cleanHeadline.isNotEmpty ||
        cleanHandle.isNotEmpty ||
        cleanAvatar.isNotEmpty) {
      _members[idx] = existing.copyWith(
        headline: cleanHeadline.isNotEmpty ? cleanHeadline : existing.headline,
        handle: cleanHandle.isNotEmpty ? cleanHandle : existing.handle,
        avatarUrl: cleanAvatar.isNotEmpty ? cleanAvatar : existing.avatarUrl,
      );
    }
    final safeName =
        displayName.trim().isNotEmpty ? displayName.trim() : 'Member';
    _messages.add(
      DirectMessage(
        id: messageId ?? 'msg-${_nextMessageId++}',
        senderId: effectiveSenderId,
        recipientId: _remoteUid ?? 'me',
        body: trimmed,
        createdAt: DateTime.now().toUtc(),
        isRead: false,
      ),
    );
    _addNotification(
      NetworkNotificationKind.message,
      safeName,
      trimmed,
      memberId: memberId,
    );
    _notify();
  }

  @override
  Future<void> reportUser({
    required String memberId,
    required String reason,
    String details = '',
  }) async {
    final cleanId = memberId.trim();
    if (cleanId.isEmpty) {
      throw const NetworkFailure('Invalid member ID.');
    }
    final trimmedReason = reason.trim();
    if (trimmedReason.length < 2 || trimmedReason.length > 80) {
      throw const NetworkFailure('Please provide a valid report reason.');
    }
    final trimmedDetails = details.trim();
    if (trimmedDetails.length > 500) {
      throw const NetworkFailure('Keep report details under 500 characters.');
    }
    _reports.add(
      SafetyReport(
        reportedUserId: cleanId,
        reason: trimmedReason,
        details: trimmedDetails,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    _notify();
    final uid = _remoteUid;
    if (uid != null) {
      _remoteSync?.reportUser(
        reporterId: uid,
        reportedUserId: cleanId,
        reason: trimmedReason,
        details: trimmedDetails,
      );
    }
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx == -1 || _notifications[idx].isRead) return;
    _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    _notify();
  }

  @override
  Future<void> markAllNotificationsRead() async {
    var changed = false;
    for (var i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  @override
  List<DirectMessage> messagesWith(String memberId) {
    if (_blockedIds.contains(memberId)) return const [];
    final thread = _messages
        .where((m) => m.senderId == memberId || m.recipientId == memberId)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return thread;
  }

  @override
  int unreadCountFrom(String memberId) {
    if (_blockedIds.contains(memberId)) return 0;
    return _messages.where((m) => m.senderId == memberId && !m.isRead).length;
  }

  @override
  Future<DirectMessage> sendMessage({
    required String currentUserId,
    required String recipientId,
    required String body,
  }) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty || trimmed.length > 2000) {
      throw const NetworkFailure(
        'Message must be between 1 and 2000 characters.',
      );
    }
    if (currentUserId.trim().isEmpty) {
      throw const NetworkFailure('Sender ID is required.');
    }
    if (currentUserId == recipientId) {
      throw const NetworkFailure('Cannot message yourself.');
    }
    if (_blockedIds.contains(recipientId)) {
      throw const NetworkFailure('Messaging is blocked for this user.');
    }
    final isConnected = _members.any(
      (m) => m.id == recipientId && m.status == ConnectionStatus.accepted,
    );
    if (!isConnected) {
      throw const NetworkFailure('Connect with this person before messaging.');
    }

    final message = DirectMessage(
      id: const Uuid().v4(),
      delivery: 'offline',
      senderId: currentUserId,
      recipientId: recipientId,
      body: trimmed,
      createdAt: DateTime.now().toUtc(),
      isRead: true,
    );
    _messages.add(message);
    _notify();
    // Hybrid delivery owns the single network write, using this message ID.
    return message;
  }

  void recordDelivery(String id, String status) {
    final index = _messages.indexWhere((m) => m.id == id);
    if (index < 0 || _changesController.isClosed) return;
    _messages[index] = _messages[index].copyWith(delivery: status);
    _notify();
  }

  @override
  Future<void> markConversationRead(String memberId) async {
    var updated = false;
    for (var i = 0; i < _messages.length; i++) {
      final msg = _messages[i];
      if (msg.senderId == memberId && !msg.isRead) {
        _messages[i] = msg.copyWith(isRead: true);
        updated = true;
      }
    }
    if (updated) _notify();
    final uid = _remoteUid;
    if (uid != null) {
      _remoteSync?.markMessagesRead(
        currentUserId: uid,
        senderId: memberId,
      );
    }
  }

  @override
  void dispose() {
    _generation++;
    _remoteSync?.unsubscribeChannel(_messagesChannel);
    _messagesChannel = null;
    _handshakes.close();
    _changesController.close();
  }
}
