enum ConnectionStatus { pending, accepted, rejected }

class ConnectionMember {
  const ConnectionMember({
    required this.id,
    required this.displayName,
    required this.headline,
    this.sharedInterest = '',
    this.status = ConnectionStatus.pending,
    this.isIncoming = true,
  });

  final String id;
  final String displayName;
  final String headline;
  final String sharedInterest;
  final ConnectionStatus status;
  final bool isIncoming;

  ConnectionMember copyWith({ConnectionStatus? status}) {
    return ConnectionMember(
      id: id,
      displayName: displayName,
      headline: headline,
      sharedInterest: sharedInterest,
      status: status ?? this.status,
      isIncoming: isIncoming,
    );
  }
}

class DirectMessage {
  const DirectMessage({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.body,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String senderId;
  final String recipientId;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  DirectMessage copyWith({bool? isRead}) {
    return DirectMessage(
      id: id,
      senderId: senderId,
      recipientId: recipientId,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }
}

class SafetyReport {
  const SafetyReport({
    required this.reportedUserId,
    required this.reason,
    this.details = '',
    required this.createdAt,
  });

  final String reportedUserId;
  final String reason;
  final String details;
  final DateTime createdAt;
}

class NetworkFailure implements Exception {
  const NetworkFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Backend-agnostic boundary mirroring PostgreSQL RLS rules for connections,
/// blocking, reporting, and private 1:1 messaging.
abstract class NetworkRepository {
  List<ConnectionMember> get pendingRequests;
  List<ConnectionMember> get acceptedConnections;
  Set<String> get blockedUserIds;
  List<SafetyReport> get reports;

  Stream<void> get changes;

  Future<void> sendConnectionRequest(ConnectionMember member);
  ConnectionStatus? statusForMember(String memberId);
  Future<void> acceptRequest(String memberId);
  Future<void> declineRequest(String memberId);
  Future<void> blockUser(String memberId);
  Future<void> reportUser({
    required String memberId,
    required String reason,
    String details = '',
  });

  List<DirectMessage> messagesWith(String memberId);
  int unreadCountFrom(String memberId);
  Future<DirectMessage> sendMessage({
    required String currentUserId,
    required String recipientId,
    required String body,
  });
  Future<void> markConversationRead(String memberId);
  void dispose();
}
