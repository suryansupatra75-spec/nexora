import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';

import 'ble_models.dart';

/// Generates a cryptographically random 16-char hex rotating ID matching the
/// `ble-ephemeral-token` Edge Function format.
String generateRotatingHexToken() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 8; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// Platform-agnostic BLE discovery interface (Android Kotlin first, iOS later).
abstract class BleService {
  Future<DiscoveryState> getStatus();
  Future<DiscoveryState> startDiscovery({
    required String ephemeralId,
    Map<String, Object?>? publicPreview,
  });
  Future<DiscoveryState> pauseDiscovery();
  Future<DiscoveryState> stopDiscovery();
  Future<void> openAppSettings();
  Future<void> updatePublicPreview(Map<String, Object?> publicPreview);
  Stream<NearbySignal> get nearbySignals;
}

/// Default implementation wired to Android `BleBridge.kt`.
class MethodChannelBleService implements BleService {
  MethodChannelBleService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel(_methodChannelName),
        _eventChannel = eventChannel ?? const EventChannel(_eventChannelName);

  static const String _methodChannelName = 'com.nexora.app/ble';
  static const String _eventChannelName = 'com.nexora.app/ble/events';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  @override
  Future<DiscoveryState> getStatus() async {
    final response = await _methodChannel.invokeMapMethod<String, dynamic>(
      'getStatus',
    );
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<DiscoveryState> startDiscovery({
    required String ephemeralId,
    Map<String, Object?>? publicPreview,
  }) async {
    if (ephemeralId.trim().isEmpty) {
      throw ArgumentError.value(
        ephemeralId,
        'ephemeralId',
        'A non-empty rotating temporary identifier is required.',
      );
    }
    final args = <String, Object?>{'ephemeralId': ephemeralId};
    if (publicPreview != null) {
      args['publicPreview'] = publicPreview;
    }
    final response = await _methodChannel.invokeMapMethod<String, dynamic>(
      'startDiscovery',
      args,
    );
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<DiscoveryState> pauseDiscovery() async {
    final response = await _methodChannel.invokeMapMethod<String, dynamic>(
      'pauseDiscovery',
    );
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<DiscoveryState> stopDiscovery() async {
    final response = await _methodChannel.invokeMapMethod<String, dynamic>(
      'stopDiscovery',
    );
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<void> openAppSettings() async {
    await _methodChannel.invokeMethod<bool>('openAppSettings');
  }

  @override
  Future<void> updatePublicPreview(Map<String, Object?> publicPreview) async {
    await _methodChannel.invokeMethod<bool>(
      'updatePublicPreview',
      {'publicPreview': publicPreview},
    );
  }

  @override
  Stream<NearbySignal> get nearbySignals {
    return _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => NearbySignal.fromMap(event as Map<Object?, Object?>));
  }
}
