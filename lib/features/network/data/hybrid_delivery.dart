import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/ble/ble_service.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/supabase/supabase_ble_token_service.dart';
import '../../../core/supabase/supabase_network_sync.dart';
import '../../../core/supabase/supabase_profile_sync.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/network_models.dart';

/// Never send private data based on a display-name lookup.
Future<String?> resolveRecipient(ConnectionMember member) async {
  if (member.status != ConnectionStatus.accepted) {
    return null;
  }
  if (isValidUuid(member.id)) {
    return member.id;
  }
  if (!SupabaseConfig.isInitialized || member.ephemeralId.isEmpty) {
    return null;
  }
  final matches =
      await SupabaseBleTokenService(client: Supabase.instance.client)
          .resolveTokens([member.ephemeralId]).timeout(
    const Duration(seconds: 5),
    onTimeout: () => [],
  );
  if (matches.length != 1 ||
      matches.single.displayName.trim() != member.displayName.trim() ||
      !isValidUuid(matches.single.id)) {
    return null;
  }
  return matches.single.id;
}

/// Android allows 220 characters per GATT action and 480 bytes including JSON.
/// Small messages remain legible to older clients. Splitting encoded bytes
/// preserves multi-byte characters and whitespace at fragment boundaries.
List<({String header, String body})> messageFrames(DirectMessage message) {
  final text = message.body;
  if (utf8.encode(jsonEncode(text)).length <= 200) {
    return [(header: 'nx0:${message.id}', body: text)];
  }
  final data = base64Url.encode(utf8.encode(text));
  final size = data.length <= 196 ? (data.length + 1) ~/ 2 : 196;
  final count = (data.length / size).ceil();
  return [
    for (var i = 0; i < count; i++)
      (
        header: 'nx1:${message.id}:$i:$count',
        body: data.substring(
          i * size,
          i == count - 1 ? data.length : (i + 1) * size,
        ),
      ),
  ];
}

class MessageAssembler {
  final _pending = <String, ({DateTime started, List<String?> parts})>{};

  ({String? id, String body})? receive(
    String peer,
    String header,
    String body,
  ) {
    if (header.startsWith('nx0:')) {
      final id = header.substring(4);
      return isValidUuid(id) ? (id: id, body: body) : null;
    }
    if (!header.startsWith('nx1:')) {
      return (id: null, body: body);
    }
    final fields = header.split(':');
    if (fields.length != 4 || !isValidUuid(fields[1])) {
      return null;
    }
    final index = int.tryParse(fields[2]);
    final count = int.tryParse(fields[3]);
    if (index == null ||
        count == null ||
        count < 2 ||
        count > 42 ||
        index < 0 ||
        index >= count ||
        body.isEmpty ||
        body.length > 196) {
      return null;
    }
    final now = DateTime.now();
    _pending.removeWhere((_, v) => now.difference(v.started).inMinutes >= 5);
    final key = '$peer:${fields[1]}';
    if (_pending.length >= 32 && !_pending.containsKey(key)) {
      _pending.remove(_pending.keys.first);
    }
    final parts = _pending
        .putIfAbsent(
          key,
          () => (started: now, parts: List<String?>.filled(count, null)),
        )
        .parts;
    if (count != parts.length) {
      return null;
    }
    parts[index] = body;
    if (parts.contains(null)) {
      return null;
    }
    _pending.remove(key);
    try {
      final text = utf8.decode(base64Url.decode(parts.join()));
      if (text.length > 2000 || text.trim().isEmpty) {
        return null;
      }
      return (id: fields[1], body: text);
    } on FormatException {
      return null;
    }
  }
}

Future<String> deliverMessage({
  required DirectMessage message,
  required ConnectionMember member,
  required BleService? ble,
  required UserProfile? profile,
  bool onlineOnly = false,
  Future<bool> Function(DirectMessage)? onlineSender,
}) async {
  if (member.status != ConnectionStatus.accepted ||
      member.id != message.recipientId ||
      (profile != null && profile.id != message.senderId)) {
    return 'failed';
  }
  var outcome = 'peer_not_live';
  if (!onlineOnly &&
      !message.body.startsWith('nxfile:') &&
      ble != null &&
      profile != null &&
      member.ephemeralId.isNotEmpty) {
    try {
      for (final frame in messageFrames(message)) {
        outcome = await ble
            .sendPeerAction(
              targetEphemeralId: member.ephemeralId,
              type: 'msg',
              displayName: profile.displayName,
              headline: frame.header,
              handle: profile.effectiveHandle,
              body: frame.body,
            )
            .timeout(const Duration(seconds: 12));
        if (outcome != 'delivered') break;
      }
      if (outcome == 'delivered') {
        return 'delivered';
      }
    } catch (_) {
      outcome = 'gatt_error';
    }
  }
  try {
    if (onlineSender != null) {
      if (await onlineSender(message)) {
        return 'delivered_online';
      }
    } else if (SupabaseConfig.isInitialized) {
      final client = Supabase.instance.client;
      final recipient = await resolveRecipient(member);
      if (recipient != null &&
          client.auth.currentUser?.id == message.senderId) {
        final id = await SupabaseNetworkSync(client: client)
            .sendMessage(
              messageId: message.id,
              senderId: message.senderId,
              recipientId: recipient,
              body: message.body,
            )
            .timeout(const Duration(seconds: 12));
        if (id == message.id) {
          return 'delivered_online';
        }
      }
    }
  } catch (_) {
    return 'failed';
  }
  if (outcome == 'discovery_paused') {
    return 'paused';
  }
  return outcome == 'peer_not_live' ? 'offline' : 'failed';
}
