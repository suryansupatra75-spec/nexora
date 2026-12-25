import 'dart:async';

import '../../../core/storage/local_store.dart';
import '../domain/network_models.dart';

/// Deterministic in-memory NetworkRepository for offline preview mode and tests.
/// Optionally persists state locally via [LocalStore] (`network_state`).
/// Enforces the exact same authorization invariants as Supabase RLS policies.
class InMemoryNetworkRepository implements NetworkRepository {
  InMemoryNetworkRepository({
    List<ConnectionMember>? initialMembers,
    List<DirectMessage>? initialMessages,
    LocalStore? localStore,
  })  : _members = List<ConnectionMember>.from(initialMembers ?? const []),
        _messages = List<DirectMessage>.from(initialMessages ?? const []),
        _localStore = localStore;

  static const String storageKey = 'network_state';

  final LocalStore? _localStore;
  final List<ConnectionMember> _members;
  final List<DirectMessage> _messages;
  final Set<String> _blockedIds = {};
  final Map<String, String> _blockedNames = {};
  final List<SafetyReport> _reports = [];
  final List<NetworkNotification> _notifications = [];
  final _changesController = StreamController<void>.broadcast();
  int _nextMessageId = 1;
  int _nextNotificationId = 1;

  Future<void> restore() async {
    final store = _localStore;
    if (store == null) return;
    final json = await store.readJson(storageKey);
    if (json == null) return;
    final rawMembers = json['members'];
    if (rawMembers is List) {
      _members.clear();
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
        _members.add(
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
    }
    final rawMessages = json['messages'];
    if (rawMessages is List) {
      _messages.clear();
      for (final item in rawMessages) {
        if (item is! Map) continue;
        final id = (item['id'] as String?)?.trim() ?? '';
        final senderId = (item['senderId'] as String?)?.trim() ?? '';
        final recipientId = (item['recipientId'] as String?)?.trim() ?? '';
        final body = (item['body'] as String?) ?? '';
        if (id.isEmpty || senderId.isEmpty || recipientId.isEmpty) continue;
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        _messages.add(
          DirectMessage(
            id: id,
            senderId: senderId,
            recipientId: recipientId,
            body: body,
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
            isRead: (item['isRead'] as bool?) ?? false,
          ),
        );
      }
      _nextMessageId = _nextNumericId(
        _messages.map((m) => m.id),
        'msg-',
      );
    }
    final rawBlocked = json['blockedIds'];
    if (rawBlocked is List) {
      _blockedIds
        ..clear()
        ..addAll(
          rawBlocked.map((e) => e.toString()).where((e) => e.isNotEmpty),
        );
    }
    final rawBlockedNames = json['blockedNames'];
    if (rawBlockedNames is Map) {
      _blockedNames.clear();
      for (final entry in rawBlockedNames.entries) {
        final key = entry.key.toString().trim();
        final value = entry.value.toString().trim();
        if (key.isNotEmpty && value.isNotEmpty) {
          _blockedNames[key] = value;
        }
      }
    }
    final rawReports = json['reports'];
    if (rawReports is List) {
      _reports.clear();
      for (final item in rawReports) {
        if (item is! Map) continue;
        final reportedId = (item['reportedUserId'] as String?)?.trim() ?? '';
        final reason = (item['reason'] as String?)?.trim() ?? '';
        if (reportedId.isEmpty || reason.isEmpty) continue;
        final createdIso = (item['createdAtIso'] as String?) ?? '';
        _reports.add(
          SafetyReport(
            reportedUserId: reportedId,
            reason: reason,
            details: (item['details'] as String?) ?? '',
            createdAt: DateTime.tryParse(createdIso) ?? DateTime.now().toUtc(),
          ),
        );
      }
    }
    final rawNotes = json['notifications'];
    if (rawNotes is List) {
      _notifications.clear();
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
        _notifications.add(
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
      _nextNotificationId = _nextNumericId(
        _notifications.map((n) => n.id),
        'notif-',
      );
    }
    if (!_changesController.isClosed) _changesController.add(null);
  }

  void _persist() {
    final store = _localStore;
    if (store == null) return;
    store.writeJson(storageKey, {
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
  }

  static String _pick(String primary, String fallback) =>
      primary.isNotEmpty ? primary : fallback;

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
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
  Map<String, String> get blockedMemberNames =>
      Map.unmodifiable(_blockedNames);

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

  void _notify() {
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
        );
        _notify();
      }
      return;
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
    if (_blockedIds.contains(member.id)) return ConnectionStatus.rejected;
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
        );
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
    if (_blockedIds.contains(memberId)) return;
    final idx = _members.indexWhere((m) => m.id == memberId);
    final label = displayName.trim().isNotEmpty ? displayName.trim() : 'Member';
    if (idx == -1) {
      _members.add(
        ConnectionMember(
          id: memberId,
          displayName: label,
          headline: headline,
          avatarUrl: avatarUrl,
          ephemeralId: ephemeralId,
          status: ConnectionStatus.accepted,
          isIncoming: false,
        ),
      );
    } else {
      final existing = _members[idx];
      if (existing.status == ConnectionStatus.accepted) return;
      _members[idx] = existing.copyWith(
        status: ConnectionStatus.accepted,
        headline: _pick(headline, existing.headline),
        avatarUrl: avatarUrl ?? existing.avatarUrl,
        ephemeralId: _pick(ephemeralId, existing.ephemeralId),
      );
    }
    _addNotification(
      NetworkNotificationKind.connectionAccepted,
      '$label accepted your request',
      'You can now connect in Network.',
      memberId: memberId,
    );
    _notify();
  }

  @override
  Future<void> receiveRequestDeclined(String memberId) async {
    final idx = _members.indexWhere((m) => m.id == memberId);
    if (idx == -1) return;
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
    _notify();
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
    _notify();
  }

  @override
  Future<void> blockUser(String memberId) async {
    final existing = memberById(memberId);
    if (existing != null && existing.displayName.trim().isNotEmpty) {
      _blockedNames[memberId] = existing.displayName.trim();
    }
    _blockedIds.add(memberId);
    _members.removeWhere((m) => m.id == memberId);
    _notifications.removeWhere((n) => n.memberId == memberId && !n.isRead);
    _notify();
  }

  @override
  Future<void> unblockUser(String memberId) async {
    final removedId = _blockedIds.remove(memberId);
    final removedName = _blockedNames.remove(memberId) != null;
    if (removedId || removedName) {
      _notify();
    }
  }

  @override
  Future<void> reset() async {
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
      await store.delete(storageKey);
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
    if (targetName.isEmpty || token.isEmpty) return;
    var changed = false;
    for (var i = 0; i < _members.length; i++) {
      final m = _members[i];
      if (m.displayName.trim().toLowerCase() == targetName &&
          m.ephemeralId != token) {
        _members[i] = m.copyWith(ephemeralId: token);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  @override
  Future<void> receiveIncomingMessage({
    required String memberId,
    required String displayName,
    required String body,
    String headline = '',
    String handle = '',
    String? avatarUrl,
  }) async {
    if (_blockedIds.contains(memberId)) return;
    final trimmed = body.trim();
    if (trimmed.isEmpty || trimmed.length > 2000) return;
    final idx = _members.indexWhere(
      (m) => m.id == memberId && m.status == ConnectionStatus.accepted,
    );
    if (idx == -1) return;
    final existing = _members[idx];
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
        id: 'msg-${_nextMessageId++}',
        senderId: memberId,
        recipientId: 'me',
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
    final trimmedReason = reason.trim();
    if (trimmedReason.length < 2 || trimmedReason.length > 80) {
      throw const NetworkFailure('Please provide a valid report reason.');
    }
    _reports.add(
      SafetyReport(
        reportedUserId: memberId,
        reason: trimmedReason,
        details: details.trim(),
        createdAt: DateTime.now().toUtc(),
      ),
    );
    _notify();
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
      id: 'msg-${_nextMessageId++}',
      senderId: currentUserId,
      recipientId: recipientId,
      body: trimmed,
      createdAt: DateTime.now().toUtc(),
      isRead: true,
    );
    _messages.add(message);
    _notify();
    return message;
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
  }

  @override
  void dispose() {
    _changesController.close();
  }
}
