import 'package:flutter/foundation.dart';

import '../../../core/storage/local_store.dart';

String connectionMemoryKey(String uid) =>
    'notes_${uid.toLowerCase().replaceAll('-', '')}';

/// A local calendar date keeps the follow-up day stable across time zones.
class ConnectionMemory {
  const ConnectionMemory({
    this.place = '',
    this.discussion = '',
    this.promise = '',
    this.followUp,
  });

  final String place;
  final String discussion;
  final String promise;
  final DateTime? followUp;

  bool get isEmpty =>
      place.trim().isEmpty &&
      discussion.trim().isEmpty &&
      promise.trim().isEmpty &&
      followUp == null;

  bool isDue(DateTime today) => followUp != null && !followUp!.isAfter(today);

  Map<String, dynamic> toJson() => {
        'place': place,
        'discussion': discussion,
        'promise': promise,
        'followUp': followUp?.toIso8601String().split('T').first,
      };

  factory ConnectionMemory.fromJson(Map<String, dynamic> json) =>
      ConnectionMemory(
        place: json['place'] as String? ?? '',
        discussion: json['discussion'] as String? ?? '',
        promise: json['promise'] as String? ?? '',
        followUp: DateTime.tryParse(json['followUp'] as String? ?? ''),
      );
}

/// Independent from connection profiles, discovery packets and chat sync.
class ConnectionMemories {
  ConnectionMemories(String accountId, {LocalStore? store})
      : _store = store ?? MethodChannelLocalStore(),
        _key = connectionMemoryKey(accountId);

  final LocalStore _store;
  final String _key;

  // Only a refresh signal crosses routes. Note contents stay account-scoped.
  static final revision = ValueNotifier<int>(0);

  Future<Map<String, ConnectionMemory>> read() async {
    final data = await _store.readJson(_key) ?? {};
    return {
      for (final entry in data.entries)
        if (entry.value is Map<String, dynamic>)
          entry.key:
              ConnectionMemory.fromJson(entry.value as Map<String, dynamic>),
    };
  }

  Future<void> save(String peerId, ConnectionMemory? memory) async {
    final data = Map<String, dynamic>.of(await _store.readJson(_key) ?? {});
    if (memory == null) {
      data.remove(peerId);
    } else {
      if (memory.isEmpty) throw ArgumentError('Empty memory');
      data[peerId] = memory.toJson();
    }
    await _store.writeJson(_key, data);
    // The Android storage adapter can swallow write failures.
    final stored = await _store.readJson(_key);
    if (stored == null ||
        stored.length != data.length ||
        (memory == null
            ? stored.containsKey(peerId)
            : !mapEquals(
                stored[peerId] as Map<String, dynamic>?,
                memory.toJson(),
              ))) {
      throw StateError('Could not verify saved connection memory');
    }
    revision.value++;
  }
}
