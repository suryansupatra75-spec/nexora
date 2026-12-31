import 'dart:convert';

import 'package:flutter/services.dart';

// The Android bridge permits only lowercase alphanumerics and underscores,
// up to 40 characters. UUIDs without hyphens fit in the per-account key.
String profileStorageKey(String uid) =>
    'profile_${uid.toLowerCase().replaceAll('-', '')}';

String nearbyStorageKey(String uid) =>
    'nearby_${uid.toLowerCase().replaceAll('-', '')}';

/// Zero-dependency app-private JSON store backed by `LocalStoreBridge.kt`.
abstract class LocalStore {
  Future<Map<String, dynamic>?> readJson(String key);
  Future<void> writeJson(String key, Map<String, dynamic> value);
  Future<void> delete(String key);
}

class MethodChannelLocalStore implements LocalStore {
  MethodChannelLocalStore({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'com.nexora.app/storage';
  final MethodChannel _channel;

  @override
  Future<Map<String, dynamic>?> readJson(String key) async {
    try {
      final raw = await _channel.invokeMethod<String>('read', {'key': key});
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeJson(String key, Map<String, dynamic> value) async {
    try {
      await _channel.invokeMethod<bool>(
        'write',
        {'key': key, 'value': jsonEncode(value)},
      );
    } catch (_) {
      // Ignore storage errors silently in unsupported environments/tests.
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _channel.invokeMethod<bool>('delete', {'key': key});
    } catch (_) {
      // Ignore storage errors silently.
    }
  }
}

class InMemoryLocalStore implements LocalStore {
  final Map<String, Map<String, dynamic>> _data = {};

  @override
  Future<Map<String, dynamic>?> readJson(String key) async => _data[key];

  @override
  Future<void> writeJson(String key, Map<String, dynamic> value) async {
    _data[key] = Map<String, dynamic>.from(value);
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
