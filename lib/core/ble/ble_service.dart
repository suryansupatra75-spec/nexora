import 'dart:async';

import 'package:flutter/services.dart';

import 'ble_models.dart';

/// Platform-agnostic BLE discovery interface (Android Kotlin first, iOS later).
abstract class BleService {
  Future<DiscoveryState> getStatus();
  Future<DiscoveryState> startDiscovery({required String ephemeralId});
  Future<DiscoveryState> pauseDiscovery();
  Future<DiscoveryState> stopDiscovery();
  Stream<NearbySignal> get nearbySignals;
}

/// Default implementation wired to Android `BleBridge.kt`.
class MethodChannelBleService implements BleService {
  MethodChannelBleService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(_methodChannelName),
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
  Future<DiscoveryState> startDiscovery({required String ephemeralId}) async {
    if (ephemeralId.trim().isEmpty) {
      throw ArgumentError.value(
        ephemeralId,
        'ephemeralId',
        'A non-empty rotating temporary identifier is required.',
      );
    }
    final response = await _methodChannel.invokeMapMethod<String, dynamic>(
      'startDiscovery',
      {'ephemeralId': ephemeralId},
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
  Stream<NearbySignal> get nearbySignals {
    return _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => NearbySignal.fromMap(event as Map<Object?, Object?>));
  }
}
