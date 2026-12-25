import 'dart:async';

import '../domain/network_models.dart';

/// Deterministic in-memory NetworkRepository for offline preview mode and tests.
/// Enforces the exact same authorization invariants as Supabase RLS policies.
class InMemoryNetworkRepository implements NetworkRepository {
  InMemoryNetworkRepository({
    List<ConnectionMember>? initialMembers,
    List<DirectMessage>? initialMessages,
  })  : _members = List<ConnectionMember>.from(initialMembers ?? const []),
        _messages = List<DirectMessage>.from(initialMessages ?? const []);

  final List<ConnectionMember> _members;
  final List<DirectMessage> _messages;
  final Set<String> _blockedIds = {};
  final List<SafetyReport> _reports = [];
  final _changesController = StreamController<void>.broadcast();
  int _nextMessageId = 1;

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
  List<SafetyReport> get reports => List.unmodifiable(_reports);

  @override
  Stream<void> get changes => _changesController.stream;

  void _notify() {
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
    if (existingIdx != -1) return;
    _members.add(
      ConnectionMember(
        id: member.id,
        displayName: member.displayName,
        headline: member.headline,
        sharedInterest: member.sharedInterest,
        status: ConnectionStatus.pending,
        isIncoming: false,
      ),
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
    _blockedIds.add(memberId);
    _members.removeWhere((m) => m.id == memberId);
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
