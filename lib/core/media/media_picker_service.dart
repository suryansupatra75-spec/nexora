import 'package:flutter/services.dart';

/// Platform-agnostic native media picker backed by `MediaPickerBridge.kt`.
///
/// Selected images are copied into app-private storage so they persist across
/// restarts and work offline without broad gallery permissions or remote URLs.
abstract class MediaPickerService {
  /// Maximum number of images returned per multi-select request.
  static const int maxGallerySelection = 6;

  /// Maximum allowed image file size in bytes (8 MB).
  static const int maxFileBytes = 8 * 1024 * 1024;

  /// Opens the system document picker for a single JPG, PNG, or WebP image.
  ///
  /// Returns the copied app-private file path, or `null` if cancelled.
  Future<String?> pickImage();

  /// Opens the system document picker in multi-select mode.
  ///
  /// Returns up to [maxCount] (clamped to 1..[maxGallerySelection]) copied
  /// app-private file paths, or an empty list if cancelled.
  Future<List<String>> pickMultipleImages({
    int maxCount = maxGallerySelection,
  });

  /// Deletes a previously imported file inside app-private media storage.
  ///
  /// Returns `true` if the file existed and was deleted, `false` otherwise.
  Future<bool> deleteMedia(String path);

  /// Deletes all imported files inside app-private media storage.
  Future<void> clearAllMedia();
}

int _clampMaxCount(int maxCount) {
  if (maxCount < 1) return 1;
  if (maxCount > MediaPickerService.maxGallerySelection) {
    return MediaPickerService.maxGallerySelection;
  }
  return maxCount;
}

/// Default implementation wired to Android `MediaPickerBridge.kt`.
class MethodChannelMediaPickerService implements MediaPickerService {
  MethodChannelMediaPickerService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.nexora.app/media';
  final MethodChannel _channel;

  @override
  Future<String?> pickImage() async {
    final path = await _channel.invokeMethod<String>('pickImage');
    if (path == null || path.isEmpty) return null;
    return path;
  }

  @override
  Future<List<String>> pickMultipleImages({
    int maxCount = MediaPickerService.maxGallerySelection,
  }) async {
    final clamped = _clampMaxCount(maxCount);
    final raw = await _channel.invokeListMethod<String>(
      'pickMultipleImages',
      <String, Object>{'maxCount': clamped},
    );
    if (raw == null || raw.isEmpty) return const <String>[];
    return raw.where((path) => path.isNotEmpty).toList(growable: false);
  }

  @override
  Future<bool> deleteMedia(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    final deleted = await _channel.invokeMethod<bool>(
      'deleteMedia',
      <String, Object>{'path': trimmed},
    );
    return deleted ?? false;
  }

  @override
  Future<void> clearAllMedia() async {
    await _channel.invokeMethod<bool>('clearAllMedia');
  }
}

/// In-memory fake implementation for unit and widget tests.
class FakeMediaPickerService implements MediaPickerService {
  FakeMediaPickerService({
    this.nextImage,
    List<String>? nextImages,
    this.deleteResult = true,
    this.error,
  }) : nextImages = List<String>.from(nextImages ?? const <String>[]);

  /// Path returned by [pickImage] (`null` simulates user cancellation).
  String? nextImage;

  /// Paths returned by [pickMultipleImages] (empty simulates cancellation).
  List<String> nextImages;

  /// Return value for [deleteMedia] when a non-empty path is passed.
  bool deleteResult;

  /// Optional error thrown by picker methods to simulate failure states.
  Object? error;

  /// Paths passed to [deleteMedia], in call order.
  final List<String> deletedPaths = <String>[];

  int pickImageCalls = 0;
  int pickMultipleCalls = 0;
  int clearAllMediaCalls = 0;

  @override
  Future<String?> pickImage() async {
    pickImageCalls++;
    final pendingError = error;
    if (pendingError != null) throw pendingError;
    return nextImage;
  }

  @override
  Future<List<String>> pickMultipleImages({
    int maxCount = MediaPickerService.maxGallerySelection,
  }) async {
    pickMultipleCalls++;
    final pendingError = error;
    if (pendingError != null) throw pendingError;
    final clamped = _clampMaxCount(maxCount);
    if (nextImages.isEmpty) return const <String>[];
    return nextImages.take(clamped).toList(growable: false);
  }

  @override
  Future<bool> deleteMedia(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    deletedPaths.add(trimmed);
    return deleteResult;
  }

  @override
  Future<void> clearAllMedia() async {
    clearAllMediaCalls++;
  }
}
