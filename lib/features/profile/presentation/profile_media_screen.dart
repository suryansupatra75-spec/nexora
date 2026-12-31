import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/media/media_picker_service.dart';
import '../../../core/theme/nexora_colors.dart';
import '../domain/user_profile.dart';
import 'photo_gallery_lightbox.dart';
import 'profile_photo_view.dart';

/// Screen 09 — Photos & Cover manager backed by native device gallery picker.
///
/// Images are copied to app-private storage by [MediaPickerService] so they
/// work offline without broad gallery permissions or URL paste fields.
class ProfileMediaScreen extends StatefulWidget {
  const ProfileMediaScreen({
    super.key,
    required this.profile,
    this.mediaPickerService,
  });

  final UserProfile profile;
  final MediaPickerService? mediaPickerService;

  @override
  State<ProfileMediaScreen> createState() => _ProfileMediaScreenState();
}

class _ProfileMediaScreenState extends State<ProfileMediaScreen> {
  static const int _maxGalleryCount = MediaPickerService.maxGallerySelection;

  late final MediaPickerService _picker;
  late UserProfile _profile;
  final Set<String> _pendingDeletes = <String>{};
  final Set<String> _addedPaths = <String>{};
  bool _didSave = false;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _picker = widget.mediaPickerService ?? MethodChannelMediaPickerService();
    _profile = widget.profile;
  }

  @override
  void dispose() {
    if (!_didSave) {
      for (final path in _addedPaths) {
        if (!_isReferenced(path, widget.profile)) {
          _deleteSafely(path);
        }
      }
    }
    super.dispose();
  }

  String _friendlyError(Object error) {
    if (error is PlatformException) {
      return switch (error.code) {
        'UNSUPPORTED_FORMAT' =>
          'Unsupported format. Choose a JPG, PNG, or WebP image.',
        'FILE_TOO_LARGE' => 'Image is too large. Max file size is 8 MB.',
        'PICKER_UNAVAILABLE' => 'Photo picker is unavailable on this device.',
        'PERMISSION_DENIED' => 'Permission was denied for the selected photo.',
        _ => error.message ?? 'Could not import photo. Please try again.',
      };
    }
    return 'Could not import photo. Please try again.';
  }

  bool _isLocalPath(String? path) {
    final trimmed = (path ?? '').trim();
    final lower = trimmed.toLowerCase();
    return trimmed.isNotEmpty &&
        !lower.startsWith('https://') &&
        !lower.startsWith('http://');
  }

  bool _isReferenced(String path, UserProfile profile) {
    return path == profile.avatarUrl ||
        path == profile.coverUrl ||
        profile.galleryPaths.contains(path);
  }

  Future<void> _deleteSafely(String path) async {
    if (!_isLocalPath(path)) return;
    try {
      await _picker.deleteMedia(path);
    } catch (_) {
      // Keep UI responsive if a previously deleted file is already absent.
    }
  }

  void _queueDeleteIfUnused(String? path, UserProfile next) {
    if (!_isLocalPath(path)) return;
    if (_isReferenced(path!, next)) return;
    _pendingDeletes.add(path);
  }

  Future<void> _pickCover() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final path = await _picker.pickImage();
      if (path != null && _didSave) {
        if (!_isReferenced(path, _profile)) {
          await _deleteSafely(path);
        }
        return;
      }
      if (!mounted) return;
      if (path != null) {
        if (!_isReferenced(path, widget.profile)) {
          _addedPaths.add(path);
        }
        final previous = _profile.coverUrl;
        final next = _profile.copyWith(coverUrl: path);
        setState(() => _profile = next);
        _queueDeleteIfUnused(previous, next);
      }
    } catch (err) {
      if (mounted) setState(() => _error = _friendlyError(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeCover() {
    final previous = _profile.coverUrl;
    final next = _profile.copyWith(clearCoverUrl: true);
    setState(() {
      _error = null;
      _profile = next;
    });
    _queueDeleteIfUnused(previous, next);
  }

  Future<void> _pickAvatar() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final path = await _picker.pickImage();
      if (path != null && _didSave) {
        if (!_isReferenced(path, _profile)) {
          await _deleteSafely(path);
        }
        return;
      }
      if (!mounted) return;
      if (path != null) {
        if (!_isReferenced(path, widget.profile)) {
          _addedPaths.add(path);
        }
        final previous = _profile.avatarUrl;
        final next = _profile.copyWith(avatarUrl: path);
        setState(() => _profile = next);
        _queueDeleteIfUnused(previous, next);
      }
    } catch (err) {
      if (mounted) setState(() => _error = _friendlyError(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeAvatar() {
    final previous = _profile.avatarUrl;
    final next = _profile.copyWith(clearAvatarUrl: true);
    setState(() {
      _error = null;
      _profile = next;
    });
    _queueDeleteIfUnused(previous, next);
  }

  Future<void> _addGalleryPhotos() async {
    final remaining = _maxGalleryCount - _profile.galleryPaths.length;
    if (_busy || remaining <= 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final picked = await _picker.pickMultipleImages(maxCount: remaining);
      if (picked.isNotEmpty && _didSave) {
        for (final path in picked) {
          if (!_isReferenced(path, _profile)) {
            await _deleteSafely(path);
          }
        }
        return;
      }
      if (!mounted) return;
      if (picked.isNotEmpty) {
        final merged = List<String>.from(_profile.galleryPaths);
        for (final path in picked) {
          if (merged.length >= _maxGalleryCount) break;
          if (!merged.contains(path)) {
            merged.add(path);
            if (!_isReferenced(path, widget.profile)) {
              _addedPaths.add(path);
            }
          }
        }
        setState(() => _profile = _profile.copyWith(galleryPaths: merged));
      }
    } catch (err) {
      if (mounted) setState(() => _error = _friendlyError(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeGalleryPhoto(String path) {
    final updated = _profile.galleryPaths
        .where((item) => item != path)
        .toList(growable: false);
    final next = _profile.copyWith(galleryPaths: updated);
    setState(() {
      _error = null;
      _profile = next;
    });
    _queueDeleteIfUnused(path, next);
  }

  void _promoteToAvatar(String path) {
    if (!mounted) return;
    final previous = _profile.avatarUrl;
    final next = _profile.copyWith(avatarUrl: path);
    setState(() => _profile = next);
    _queueDeleteIfUnused(previous, next);
  }

  void _promoteToCover(String path) {
    if (!mounted) return;
    final previous = _profile.coverUrl;
    final next = _profile.copyWith(coverUrl: path);
    setState(() => _profile = next);
    _queueDeleteIfUnused(previous, next);
  }

  void _openLightbox(int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoGalleryLightbox(
          photos: _profile.galleryPaths,
          initialIndex: index,
          onSetAsAvatar: _promoteToAvatar,
          onSetAsCover: _promoteToCover,
          onRemove: (path) {
            if (!mounted) return;
            _removeGalleryPhoto(path);
          },
        ),
      ),
    );
  }

  void _openTileActions(String path, int index) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.bgSurfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.palette.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(
                  Icons.account_circle_outlined,
                  color: context.palette.textSecondary,
                ),
                title: const Text('Set as Profile Photo'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _promoteToAvatar(path);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.panorama_outlined,
                  color: context.palette.textSecondary,
                ),
                title: const Text('Set as Cover Image'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _promoteToCover(path);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.fullscreen_rounded,
                  color: context.palette.textSecondary,
                ),
                title: const Text('View Full Size'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openLightbox(index);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: context.palette.error,
                ),
                title: Text(
                  'Remove from Gallery',
                  style: TextStyle(color: context.palette.error),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _removeGalleryPhoto(path);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    if (_didSave) return;
    _didSave = true;
    for (final path in _pendingDeletes) {
      if (!_isReferenced(path, _profile)) {
        await _deleteSafely(path);
      }
    }
    if (mounted) {
      Navigator.of(context).pop(_profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = _profile.galleryPaths;
    final hasRoom = photos.length < _maxGalleryCount;
    final itemCount = hasRoom ? photos.length + 1 : photos.length;
    final safeName = _profile.displayName.trim().isEmpty
        ? 'NEXORA Member'
        : _profile.displayName.trim();

    return Scaffold(
      backgroundColor: context.palette.bgCanvas,
      appBar: AppBar(
        backgroundColor: context.palette.bgCanvas,
        title: const Text('Photos & Cover'),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: Text(
              'Done',
              style: TextStyle(
                color: context.palette.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (_error != null) ...[
            _ErrorBanner(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
          ],
          _LivePreviewCard(
            profile: _profile,
            safeName: safeName,
            busy: _busy,
            onPickCover: _pickCover,
            onRemoveCover: _profile.coverUrl != null ? _removeCover : null,
            onPickAvatar: _pickAvatar,
            onRemoveAvatar: _profile.avatarUrl != null ? _removeAvatar : null,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Tap cover or photo to choose from your gallery.',
              style: TextStyle(
                color: context.palette.textMuted,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Text(
                'Gallery',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontFamily: 'NexoraEditorial',
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: context.palette.bgSurfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: context.palette.borderSubtle),
                ),
                child: Text(
                  '${photos.length} / $_maxGalleryCount',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: hasRoom && !_busy ? _addGalleryPhotos : null,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Photos'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.85,
            ),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index >= photos.length) {
                return _EmptyGallerySlot(
                  onTap: _busy ? null : _addGalleryPhotos,
                );
              }
              final path = photos[index];
              return _GalleryTile(
                path: path,
                onTap: () => _openTileActions(path, index),
                onRemove: () => _removeGalleryPhoto(path),
              );
            },
          ),
          const SizedBox(height: 20),
          Text(
            'JPG, PNG, or WebP · Max 8 MB each · Stored privately on device.',
            style: TextStyle(color: context.palette.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _LivePreviewCard extends StatelessWidget {
  const _LivePreviewCard({
    required this.profile,
    required this.safeName,
    required this.busy,
    required this.onPickCover,
    required this.onPickAvatar,
    this.onRemoveCover,
    this.onRemoveAvatar,
  });

  final UserProfile profile;
  final String safeName;
  final bool busy;
  final VoidCallback onPickCover;
  final VoidCallback onPickAvatar;
  final VoidCallback? onRemoveCover;
  final VoidCallback? onRemoveAvatar;

  @override
  Widget build(BuildContext context) {
    final hasCover = (profile.coverUrl ?? '').trim().isNotEmpty;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final coverCacheWidth = (MediaQuery.sizeOf(context).width * dpr).round();

    return Container(
      decoration: BoxDecoration(
        color: context.palette.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 152,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 120,
                  child: GestureDetector(
                    onTap: busy ? null : onPickCover,
                    onLongPress: onRemoveCover,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ProfilePhotoView(
                          source: profile.coverUrl,
                          fit: BoxFit.cover,
                          cacheWidth: coverCacheWidth,
                          fallback: const ProfileCoverFallback(),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                context.palette.bgCanvas.withOpacity(0.16),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hasCover && onRemoveCover != null) ...[
                                _SmallOverlayPill(
                                  icon: Icons.delete_outline_rounded,
                                  label: 'Remove',
                                  onTap: onRemoveCover!,
                                ),
                                const SizedBox(width: 6),
                              ],
                              _SmallOverlayPill(
                                icon: Icons.camera_alt_outlined,
                                label: hasCover ? 'Change' : 'Add cover',
                                onTap: onPickCover,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 0,
                  child: GestureDetector(
                    onTap: busy ? null : onPickAvatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: context.palette.bgSurface,
                            shape: BoxShape.circle,
                          ),
                          child: ProfileAvatar(
                            name: safeName,
                            source: profile.avatarUrl,
                            size: 64,
                            fontSize: 24,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 2,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: context.palette.bgSurfaceElevated,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.palette.bgSurface,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 12,
                              color: context.palette.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        safeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontFamily: 'NexoraEditorial',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${profile.effectiveHandle}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.palette.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRemoveAvatar != null)
                  TextButton(
                    onPressed: busy ? null : onRemoveAvatar,
                    child: Text(
                      'Remove photo',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallOverlayPill extends StatelessWidget {
  const _SmallOverlayPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.bgSurface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: context.palette.textPrimary),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    required this.path,
    required this.onTap,
    required this.onRemove,
  });

  final String path;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final thumbCacheWidth = (140 * dpr).round();
    return Material(
      color: context.palette.bgSurface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ProfilePhotoView(
              source: path,
              fit: BoxFit.cover,
              cacheWidth: thumbCacheWidth,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 36,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      context.palette.bgCanvas.withOpacity(0.5),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: context.palette.bgSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: context.palette.textPrimary,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 6,
              bottom: 4,
              child: Icon(
                Icons.more_horiz_rounded,
                size: 16,
                color: context.palette.textPrimary.withOpacity(0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyGallerySlot extends StatelessWidget {
  const _EmptyGallerySlot({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.bgSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.palette.borderSubtle),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_photo_alternate_outlined,
                color: context.palette.textSecondary,
                size: 24,
              ),
              const SizedBox(height: 6),
              Text(
                'Add',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: context.palette.error.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.palette.error.withOpacity(0.32)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: context.palette.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: context.palette.error, fontSize: 12),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Dismiss',
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: context.palette.error,
            ),
          ),
        ],
      ),
    );
  }
}
