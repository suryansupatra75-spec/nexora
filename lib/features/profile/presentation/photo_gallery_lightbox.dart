import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import 'profile_photo_view.dart';

/// Full-screen swipeable dark gallery lightbox.
///
/// When action callbacks are omitted, renders in read-only mode (used on
/// public profiles).
class PhotoGalleryLightbox extends StatefulWidget {
  const PhotoGalleryLightbox({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.onSetAsAvatar,
    this.onSetAsCover,
    this.onRemove,
  });

  final List<String> photos;
  final int initialIndex;
  final ValueChanged<String>? onSetAsAvatar;
  final ValueChanged<String>? onSetAsCover;
  final ValueChanged<String>? onRemove;

  @override
  State<PhotoGalleryLightbox> createState() => _PhotoGalleryLightboxState();
}

class _PhotoGalleryLightboxState extends State<PhotoGalleryLightbox> {
  late final PageController _pageController;
  late List<String> _photos;
  late int _currentIndex;
  bool _closing = false;

  bool get _hasActions =>
      widget.onSetAsAvatar != null ||
      widget.onSetAsCover != null ||
      widget.onRemove != null;

  @override
  void initState() {
    super.initState();
    _photos = List<String>.from(widget.photos);
    final maxIdx = _photos.isEmpty ? 0 : _photos.length - 1;
    _currentIndex = _clampIndex(widget.initialIndex, maxIdx);
    _pageController = PageController(initialPage: _currentIndex);
  }

  int _clampIndex(int index, int maxIndex) {
    if (index < 0) return 0;
    if (index > maxIndex) return maxIndex;
    return index;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String get _currentPath => _photos[_currentIndex];

  void _handleSetAvatar() {
    if (_closing || _photos.isEmpty) return;
    widget.onSetAsAvatar?.call(_currentPath);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Updated profile photo')),
    );
  }

  void _handleSetCover() {
    if (_closing || _photos.isEmpty) return;
    widget.onSetAsCover?.call(_currentPath);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Updated cover image')),
    );
  }

  void _handleRemove() {
    if (_closing || _photos.isEmpty) return;
    final removed = _currentPath;
    if (_photos.length <= 1) {
      _closing = true;
      widget.onRemove?.call(removed);
      Navigator.of(context).pop();
      return;
    }
    widget.onRemove?.call(removed);
    setState(() {
      _photos.removeAt(_currentIndex);
      if (_currentIndex >= _photos.length) {
        _currentIndex = _photos.length - 1;
      }
    });
    final target = _currentIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_photos.isEmpty) {
      return const SizedBox.shrink();
    }

    return Scaffold(
      backgroundColor: context.palette.dark
          ? context.palette.bgCanvas
          : context.palette.primary,
      appBar: AppBar(
        backgroundColor: context.palette.dark
            ? context.palette.bgCanvas
            : context.palette.primary,
        foregroundColor: context.palette.dark
            ? context.palette.textPrimary
            : context.palette.bgSurface,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        title: Text(
          '${_currentIndex + 1} / ${_photos.length}',
          style: TextStyle(
            color: context.palette.dark
                ? context.palette.textPrimary
                : context.palette.bgSurface,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _photos.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              itemBuilder: (context, index) {
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: ProfilePhotoView(
                      source: _photos[index],
                      fit: BoxFit.contain,
                      fallback: const _MissingPhotoState(),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_hasActions)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: context.palette.bgSurface,
                  border: Border(
                    top: BorderSide(color: context.palette.borderSubtle),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (widget.onSetAsAvatar != null)
                      _LightboxAction(
                        icon: Icons.account_circle_outlined,
                        label: 'Set Photo',
                        onTap: _handleSetAvatar,
                      ),
                    if (widget.onSetAsCover != null)
                      _LightboxAction(
                        icon: Icons.panorama_outlined,
                        label: 'Set Cover',
                        onTap: _handleSetCover,
                      ),
                    if (widget.onRemove != null)
                      _LightboxAction(
                        icon: Icons.delete_outline_rounded,
                        label: 'Remove',
                        color: context.palette.error,
                        onTap: _handleRemove,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LightboxAction extends StatelessWidget {
  const _LightboxAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color ?? context.palette.textPrimary, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color ?? context.palette.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingPhotoState extends StatelessWidget {
  const _MissingPhotoState();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.broken_image_outlined,
          color: context.palette.dark
              ? context.palette.textPrimary
              : context.palette.bgSurface,
          size: 40,
        ),
        const SizedBox(height: 8),
        Text(
          'Photo unavailable',
          style: TextStyle(
            color: context.palette.dark
                ? context.palette.textPrimary
                : context.palette.bgSurface,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
