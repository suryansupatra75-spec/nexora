import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/network/domain/network_models.dart';
import 'supabase_profile_sync.dart';

/// Mirrors network actions (`connections`, `blocks`, `reports`, `messages`)
/// and live Realtime message delivery under strict PostgreSQL RLS.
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
    final req = requesterId.trim();
    final addr = addresseeId.trim();
    if (!isValidUuid(req) || !isValidUuid(addr)) return;
    try {
      await client.from('connections').insert(<String, dynamic>{
        'requester_id': req,
        'addressee_id': addr,
        'status': 'pending',
      });
    } catch (error) {
      debugPrint('Supabase sendConnectionRequest failed: $error');
    }
  }

  Future<void> respondToRequest({
    required String currentUserId,
    required String requesterId,
    required bool accept,
  }) async {
    final uid = currentUserId.trim();
    final req = requesterId.trim();
    if (!isValidUuid(uid) || !isValidUuid(req)) return;
    try {
      await client
          .from('connections')
          .update(<String, dynamic>{
            'status': accept ? 'accepted' : 'rejected',
          })
          .eq('requester_id', req)
          .eq('addressee_id', uid)
          .eq('status', 'pending');
    } catch (error) {
      debugPrint('Supabase respondToRequest failed: $error');
    }
  }

  Future<void> blockUser({
    required String blockerId,
    required String blockedId,
  }) async {
    final a = blockerId.trim();
    final b = blockedId.trim();
    if (!isValidUuid(a) || !isValidUuid(b)) return;
    try {
      await client.from('blocks').upsert(
        <String, dynamic>{
          'blocker_id': a,
          'blocked_id': b,
        },
        ignoreDuplicates: true,
      );
    } catch (error) {
      debugPrint('Supabase blockUser failed: $error');
    }
  }

  Future<void> unblockUser({
    required String blockerId,
    required String blockedId,
  }) async {
    final a = blockerId.trim();
    final b = blockedId.trim();
    if (!isValidUuid(a) || !isValidUuid(b)) return;
    try {
      await client
          .from('blocks')
          .delete()
          .eq('blocker_id', a)
          .eq('blocked_id', b);
    } catch (error) {
      debugPrint('Supabase unblockUser failed: $error');
    }
  }

  Future<void> reportUser({
    required String reporterId,
    required String reportedUserId,
    required String reason,
    String details = '',
  }) async {
    final rep = reporterId.trim();
    final target = reportedUserId.trim();
    if (!isValidUuid(rep) || !isValidUuid(target)) return;
    try {
      await client.from('reports').insert(<String, dynamic>{
        'reporter_id': rep,
        'reported_user_id': target,
        'reason': reason.trim(),
        'details': details.trim(),
        'status': 'open',
      });
    } catch (error) {
      debugPrint('Supabase reportUser failed: $error');
    }
  }

  Future<String?> sendMessage({
    required String messageId,
    required String senderId,
    required String recipientId,
    required String body,
  }) async {
    final from = senderId.trim();
    final to = recipientId.trim();
    if (!isValidUuid(from) || !isValidUuid(to)) return null;
    try {
      final row = await client
          .from('messages')
          .insert(<String, dynamic>{
            'id': messageId,
            'sender_id': from,
            'recipient_id': to,
            'body': body.trim(),
          })
          .select('id')
          .single();
      return row['id'] as String?;
    } on PostgrestException catch (error) {
      // A previous write may have succeeded before a connection timeout.
      if (error.code != '23505') return null;
      final prior = await client
          .from('messages')
          .select('body')
          .eq('id', messageId)
          .eq('sender_id', from)
          .eq('recipient_id', to)
          .maybeSingle();
      return prior?['body'] == body.trim() ? messageId : null;
    } catch (error) {
      debugPrint('Supabase sendMessage failed: $error');
      return null;
    }
  }

  Future<List<DirectMessage>> fetchMessagesForUser(
    String currentUserId, {
    int limit = 100,
  }) async {
    final uid = currentUserId.trim();
    if (!isValidUuid(uid)) return const <DirectMessage>[];
    try {
      final rows = await client
          .from('messages')
          .select()
          .or('sender_id.eq.$uid,recipient_id.eq.$uid')
          .order('created_at', ascending: false)
          .limit(limit);
      final result = <DirectMessage>[];
      for (final raw in rows) {
        final msg = _parseMessageRow(raw, uid);
        if (msg != null) result.add(msg);
      }
      return result.reversed.toList();
    } catch (error) {
      debugPrint('Supabase fetchMessagesForUser failed: $error');
      return const <DirectMessage>[];
    }
  }

  Future<void> markMessagesRead({
    required String currentUserId,
    required String senderId,
  }) async {
    final uid = currentUserId.trim();
    final from = senderId.trim();
    if (!isValidUuid(uid) || !isValidUuid(from)) return;
    try {
      await client
          .from('messages')
          .update(<String, dynamic>{
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('recipient_id', uid)
          .eq('sender_id', from)
          .isFilter('read_at', null);
    } catch (error) {
      debugPrint('Supabase markMessagesRead failed: $error');
    }
  }

  RealtimeChannel? subscribeIncomingMessages({
    required String currentUserId,
    required void Function(DirectMessage message) onMessage,
  }) {
    final uid = currentUserId.trim();
    if (!isValidUuid(uid)) return null;
    final channel = client.channel('nexora-messages-$uid');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: uid,
          ),
          callback: (payload) {
            final msg = _parseMessageRow(payload.newRecord, uid);
            if (msg != null) onMessage(msg);
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel? channel) async {
    if (channel == null) return;
    try {
      await client.removeChannel(channel);
    } catch (error) {
      debugPrint('Supabase unsubscribeChannel failed: $error');
    }
  }

  DirectMessage? _parseMessageRow(
    Map<String, dynamic> raw,
    String currentUserId,
  ) {
    final id = raw['id'] as String?;
    final senderId = raw['sender_id'] as String?;
    final recipientId = raw['recipient_id'] as String?;
    final body = raw['body'] as String?;
    if (id == null || senderId == null || recipientId == null || body == null) {
      return null;
    }
    final createdAt = DateTime.tryParse(raw['created_at'] as String? ?? '') ??
        DateTime.now().toUtc();
    final isOwn = senderId == currentUserId;
    final readAt = raw['read_at'];
    return DirectMessage(
      id: id,
      senderId: senderId,
      recipientId: recipientId,
      body: body,
      createdAt: createdAt.toUtc(),
      isRead: isOwn || readAt != null,
    );
  }

  Future<List<ConnectionMember>> fetchConnections(String currentUserId) async {
    final uid = currentUserId.trim();
    if (!isValidUuid(uid)) return const <ConnectionMember>[];
    try {
      final rows = await client
          .from('connections')
          .select()
          .or('requester_id.eq.$uid,addressee_id.eq.$uid');
      final result = <ConnectionMember>[];
      for (final raw in rows) {
        final requesterId = raw['requester_id'] as String?;
        final addresseeId = raw['addressee_id'] as String?;
        final statusStr = raw['status'] as String?;
        if (requesterId == null || addresseeId == null || statusStr == null) {
          continue;
        }
        final isIncoming = addresseeId == uid;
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
      if (result.isEmpty) return result;
      final profiles = await client
          .from('profiles')
          .select(
            'id,display_name,headline,handle,avatar_url,skills,interests,is_public',
          )
          .inFilter('id', result.map((m) => m.id).toList());
      final byId = {for (final row in profiles) row['id']: row};
      return result.map((member) {
        final row = byId[member.id];
        if (row == null || row['is_public'] != true) return member;
        return member.copyWith(
          displayName: row['display_name'] as String?,
          headline: row['headline'] as String?,
          handle: row['handle'] as String?,
          avatarUrl: row['avatar_url'] as String?,
          skills: (row['skills'] as List?)?.whereType<String>().toList(),
          interests: (row['interests'] as List?)?.whereType<String>().toList(),
        );
      }).toList();
    } catch (error) {
      debugPrint('Supabase fetchConnections failed: $error');
      return const <ConnectionMember>[];
    }
  }
}
