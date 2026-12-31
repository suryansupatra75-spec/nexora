import 'dart:async';

import 'package:flutter/services.dart';

import 'ble_models.dart';

/// Platform-agnostic BLE discovery contract.
/// Keeps UI isolated from Android Kotlin / future iOS CoreBluetooth details.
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
  Future<void> updateLocalAvatar(String? avatarPath);
  Future<void> clearPeerAvatars();
  Future<void> updateBlockedNames(List<String> names);
  Future<String> sendPeerAction({
    required String targetEphemeralId,
    required String type,
    required String displayName,
    String headline = '',
    String handle = '',
    String body = '',
  });
  Stream<NearbySignal> get nearbySignals;
  Stream<PeerConnectionAction> get peerActions;
  Stream<String> get navigationEvents;
}

/// Default MethodChannel/EventChannel bridge wired to Android `BleBridge.kt`.
class MethodChannelBleService implements BleService {
  MethodChannelBleService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(_methodName),
        _eventChannel = eventChannel ?? const EventChannel(_eventName);

  static const String _methodName = 'com.nexora.app/ble';
  static const String _eventName = 'com.nexora.app/ble/events';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<dynamic>? _sharedEvents;

  Stream<dynamic> get _rawEvents {
    return _sharedEvents ??= _eventChannel.receiveBroadcastStream();
  }

  @override
  Future<DiscoveryState> getStatus() async {
    final response =
        await _methodChannel.invokeMapMethod<String, dynamic>('getStatus');
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<DiscoveryState> startDiscovery({
    required String ephemeralId,
    Map<String, Object?>? publicPreview,
  }) async {
    final response = await _methodChannel.invokeMapMethod<String, dynamic>(
      'startDiscovery',
      {
        'ephemeralId': ephemeralId,
        if (publicPreview != null) 'publicPreview': publicPreview,
      },
    );
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<DiscoveryState> pauseDiscovery() async {
    final response =
        await _methodChannel.invokeMapMethod<String, dynamic>('pauseDiscovery');
    return DiscoveryState.fromWire(response?['state'] as String?);
  }

  @override
  Future<DiscoveryState> stopDiscovery() async {
    final response =
        await _methodChannel.invokeMapMethod<String, dynamic>('stopDiscovery');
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
  Future<void> updateLocalAvatar(String? avatarPath) async {
    await _methodChannel.invokeMethod<bool>(
      'updateLocalAvatar',
      {'avatarPath': avatarPath ?? ''},
    );
  }

  Future<void> refreshPreviews(Iterable<String> tokens) async {
    await _methodChannel.invokeMethod<bool>(
      'refreshPreviews',
      {'tokens': tokens.take(12).toList()},
    );
  }

  @override
  Future<void> clearPeerAvatars() async {
    await _methodChannel.invokeMethod<bool>('clearPeerAvatars');
  }

  @override
  Future<void> updateBlockedNames(List<String> names) async {
    await _methodChannel.invokeMethod<bool>(
      'updateBlockedNames',
      {'names': names},
    );
  }

  @override
  Future<String> sendPeerAction({
    required String targetEphemeralId,
    required String type,
    required String displayName,
    String headline = '',
    String handle = '',
    String body = '',
  }) async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>(
        'sendPeerAction',
        {
          'targetEphemeralId': targetEphemeralId,
          'type': type,
          'displayName': displayName,
          'headline': headline,
          'handle': handle,
          if (body.isNotEmpty) 'body': body,
        },
      );
      if (result is String && result.isNotEmpty) return result;
      if (result == true) return 'delivered';
      return 'gatt_error';
    } on PlatformException {
      return 'gatt_error';
    }
  }

  @override
  Stream<NearbySignal> get nearbySignals {
    return _rawEvents
        .where(
          (event) =>
              event is Map &&
              event['eventType'] != 'action' &&
              event['eventType'] != 'navigate',
        )
        .map((event) => NearbySignal.fromMap(event as Map));
  }

  @override
  Stream<PeerConnectionAction> get peerActions {
    return _rawEvents
        .where((event) => event is Map && event['eventType'] == 'action')
        .map((event) => PeerConnectionAction.fromMap(event as Map));
  }

  @override
  Stream<String> get navigationEvents {
    return _rawEvents
        .where((event) => event is Map && event['eventType'] == 'navigate')
        .map((event) => (event as Map)['tab']?.toString() ?? '')
        .where((tab) => tab.isNotEmpty);
  }
}
