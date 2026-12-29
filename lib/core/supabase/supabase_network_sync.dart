import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/network/domain/network_models.dart';
import 'supabase_profile_sync.dart';

/// Mirrors network actions (`connections`, `blocks`, `reports`, `messages`)
/// to Supabase PostgreSQL under strict RLS for authenticated UUID peers.
///
/// Local BLE peer IDs (e.g. `peer_alice`) are safely skipped so offline
/// proximity discovery never triggers UUID cast errors.
class SupabaseNetworkSync {
  SupabaseNetworkSync({required this.client});

  final SupabaseClient client;

  Future<void> sendConnectionRequest({
    required String requesterId,
    required String addresseeId,
  }) async {
    if (!isValidUuid(requesterId) || !isValidUuid(addresseeId)) return;
    try {
      await client.from('connections').insert(<String, dynamic>{
        'requester_id': requesterId,
        'addressee_id': addresseeId,
        'status': 'pending',
      });
    } catch (_) {}
  }

  Future<void> respondToRequest({
    required String currentUserId,
    required String requesterId,
    required bool accept,
  }) async {
    if (!isValidUuid(currentUserId) || !isValidUuid(requesterId)) return;
    try {
      await client
          .from('connections')
          .update(<String, dynamic>{
            'status': accept ? 'accepted' : 'rejected',
          })
          .eq('requester_id', requesterId)
          .eq('addressee_id', currentUserId)
          .eq('status', 'pending');
    } catch (_) {}
  }

  Future<void> blockUser({
    required String blockerId,
    required String blockedId,
  }) async {
    if (!isValidUuid(blockerId) || !isValidUuid(blockedId)) return;
    try {
      await client.from('blocks').upsert(
        <String, dynamic>{
          'blocker_id': blockerId,
          'blocked_id': blockedId,
        },
        ignoreDuplicates: true,
      );
    } catch (_) {}
  }

  Future<void> unblockUser({
    required String blockerId,
    required String blockedId,
  }) async {
    if (!isValidUuid(blockerId) || !isValidUuid(blockedId)) return;
    try {
      await client
          .from('blocks')
          .delete()
          .eq('blocker_id', blockerId)
          .eq('blocked_id', blockedId);
    } catch (_) {}
  }

  Future<void> reportUser({
    required String reporterId,
    required String reportedUserId,
    required String reason,
    String details = '',
  }) async {
    if (!isValidUuid(reporterId) || !isValidUuid(reportedUserId)) return;
    try {
      await client.from('reports').insert(<String, dynamic>{
        'reporter_id': reporterId,
        'reported_user_id': reportedUserId,
        'reason': reason.trim(),
        'details': details.trim(),
        'status': 'open',
      });
    } catch (_) {}
  }

  Future<void> sendMessage({
    required String senderId,
    required String recipientId,
    required String body,
  }) async {
    if (!isValidUuid(senderId) || !isValidUuid(recipientId)) return;
    try {
      await client.from('messages').insert(<String, dynamic>{
        'sender_id': senderId,
        'recipient_id': recipientId,
        'body': body.trim(),
      });
    } catch (_) {}
  }

  Future<List<ConnectionMember>> fetchConnections(String currentUserId) async {
    if (!isValidUuid(currentUserId)) return const <ConnectionMember>[];
    try {
      final rows = await client
          .from('connections')
          .select()
          .or('requester_id.eq.$currentUserId,addressee_id.eq.$currentUserId');
      final result = <ConnectionMember>[];
      for (final raw in rows) {
        final requesterId = raw['requester_id'] as String?;
        final addresseeId = raw['addressee_id'] as String?;
        final statusStr = raw['status'] as String?;
        if (requesterId == null || addresseeId == null || statusStr == null) {
          continue;
        }
        final isIncoming = addresseeId == currentUserId;
        final otherId = isIncoming ? requesterId : addresseeId;
        final status = switch (statusStr) {
          'accepted' => ConnectionStatus.accepted,
          'rejected' => ConnectionStatus.rejected,
          _ => ConnectionStatus.pending,
        };
        result.add(
          ConnectionMember(
            id: otherId,
            displayName: 'NEXORA Member',
            headline: '',
            status: status,
            isIncoming: isIncoming,
          ),
        );
      }
      return result;
    } catch (_) {
      return const <ConnectionMember>[];
    }
  }
}
