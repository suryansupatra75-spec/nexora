enum ConnectionStatus { pending, accepted, rejected }

class ConnectionMember {
  const ConnectionMember({
    required this.id,
    required this.displayName,
    required this.headline,
    this.sharedInterest = '',
    this.avatarUrl,
    this.ephemeralId = '',
    this.status = ConnectionStatus.pending,
    this.isIncoming = true,
    this.bio = '',
    this.handle = '',
    this.skills = const [],
    this.interests = const [],
  });

  final String id;
  final String displayName;
  final String headline;
  final String sharedInterest;
  final String? avatarUrl;
  final String ephemeralId;
  final ConnectionStatus status;
  final bool isIncoming;
  final String bio;
  final String handle;
  final List<String> skills;
  final List<String> interests;

  ConnectionMember copyWith({
    ConnectionStatus? status,
    String? displayName,
    String? headline,
    String? avatarUrl,
    String? ephemeralId,
    bool? isIncoming,
    String? bio,
    String? handle,
    List<String>? skills,
    List<String>? interests,
  }) {
    return ConnectionMember(
      id: id,
      displayName: displayName ?? this.displayName,
      headline: headline ?? this.headline,
      sharedInterest: sharedInterest,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      ephemeralId: ephemeralId ?? this.ephemeralId,
      status: status ?? this.status,
      isIncoming: isIncoming ?? this.isIncoming,
      bio: bio ?? this.bio,
      handle: handle ?? this.handle,
      skills: skills ?? this.skills,
      interests: interests ?? this.interests,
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
    this.delivery = '',
  });

  final String id;
  final String senderId;
  final String recipientId;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  final String delivery;

  DirectMessage copyWith({bool? isRead, String? delivery}) {
    return DirectMessage(
      id: id,
      senderId: senderId,
      recipientId: recipientId,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      delivery: delivery ?? this.delivery,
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

enum NetworkNotificationKind {
  connectionRequest,
  connectionAccepted,
  connectionDeclined,
  message,
}

class NetworkNotification {
  const NetworkNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.memberId = '',
    this.isRead = false,
  });

  final String id;
  final NetworkNotificationKind kind;
  final String title;
  final String body;
  final DateTime createdAt;
  final String memberId;
  final bool isRead;

  NetworkNotification copyWith({bool? isRead}) {
    return NetworkNotification(
      id: id,
      kind: kind,
      title: title,
      body: body,
      createdAt: createdAt,
      memberId: memberId,
      isRead: isRead ?? this.isRead,
    );
  }
}

class NetworkFailure implements Exception {
  const NetworkFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Backend-agnostic boundary mirroring PostgreSQL RLS rules for connections,
/// blocking, reporting, notifications, and private 1:1 messaging.
abstract class NetworkRepository {
  List<ConnectionMember> get pendingRequests;
  List<ConnectionMember> get acceptedConnections;
  Set<String> get blockedUserIds;
  Map<String, String> get blockedMemberNames;
  List<SafetyReport> get reports;
  List<NetworkNotification> get notifications;
  int get unreadNotificationCount;
  int get totalUnreadMessages;

  Stream<void> get changes;

  Future<void> sendConnectionRequest(ConnectionMember member);
  Future<ConnectionStatus> receiveIncomingRequest(ConnectionMember member);
  Future<void> receiveRequestAccepted(
    String memberId, {
    String displayName = '',
    String headline = '',
    String? avatarUrl,
    String ephemeralId = '',
  });
  Future<void> receiveRequestDeclined(String memberId);
  ConnectionStatus? statusForMember(String memberId);
  ConnectionMember? memberById(String memberId);
  Future<void> acceptRequest(String memberId);
  Future<void> declineRequest(String memberId);
  Future<void> blockUser(String memberId);
  Future<void> unblockUser(String memberId);
  Future<void> reset();
  Future<void> updateMemberEphemeralId(
    String displayName,
    String ephemeralId,
  );
  Future<void> receiveIncomingMessage({
    String? messageId,
    required String memberId,
    required String displayName,
    required String body,
    String headline = '',
    String handle = '',
    String? avatarUrl,
  });
  Future<void> reportUser({
    required String memberId,
    required String reason,
    String details = '',
  });

  Future<void> markNotificationRead(String notificationId);
  Future<void> markAllNotificationsRead();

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
