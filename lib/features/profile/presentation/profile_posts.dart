import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../../../core/widgets/micro_motion.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/media/media_picker_service.dart';
import '../../../core/supabase/supabase_profile_sync.dart';

/// Reads only published objects. Local gallery files never upload implicitly.
class ProfilePosts extends StatefulWidget {
  const ProfilePosts({
    super.key,
    required this.author,
    this.own = false,
    this.picker,
  });

  final String author;
  final bool own;
  final MediaPickerService? picker;

  @override
  State<ProfilePosts> createState() => _ProfilePostsState();
}

class _ProfilePostsState extends State<ProfilePosts> {
  final _downloads = <String, Future<Uint8List>>{};
  List<String> _photos = [];
  List<Map<String, dynamic>> _opportunities = [];
  bool _failed = false;
  bool _busy = false;
  int _revision = 0;

  SupabaseClient get _client => Supabase.instance.client;

  bool get _ready => SupabaseConfig.isInitialized && isValidUuid(widget.author);
  bool get _canPublish =>
      widget.own && _ready && _client.auth.currentUser?.id == widget.author;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ProfilePosts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.author != oldWidget.author || widget.own != oldWidget.own) {
      _photos = [];
      _opportunities = [];
      _failed = false;
      _busy = false;
      _downloads.clear();
      _load();
    }
  }

  Future<void> _load() async {
    final revision = ++_revision;
    if (!_ready) {
      return;
    }
    final author = widget.author;
    final own = widget.own;
    setState(() => _busy = true);
    var failed = false;
    List<String> photos = [];
    List<Map<String, dynamic>> opportunities = [];
    await Future.wait<void>([
      () async {
        try {
          final objects = await _client.storage.from('profile-posts').list(
                path: author,
                searchOptions: const SearchOptions(
                  limit: 100,
                  sortBy: SortBy(column: 'created_at', order: 'desc'),
                ),
              );
          photos = objects
              .where(
                (e) =>
                    RegExp(r'^[a-f0-9-]{36}\.(jpg|png|webp)$').hasMatch(e.name),
              )
              .map((e) => '$author/${e.name}')
              .toList();
        } catch (_) {
          failed = true;
        }
      }(),
      () async {
        try {
          final query = _client
              .from('opportunities')
              .select('title,description,kind,visible_nearby')
              .eq('author_id', author)
              .eq('is_active', true);
          final rows =
              await query.order('created_at', ascending: false).limit(20);
          opportunities = rows
              .where((row) => own || row['visible_nearby'] == true)
              .toList();
        } catch (_) {
          failed = true;
        }
      }(),
    ]);
    if (!mounted || revision != _revision) {
      return;
    }
    setState(() {
      _downloads.clear();
      _photos = photos;
      _opportunities = opportunities;
      _failed = failed;
      _busy = false;
    });
  }

  Future<void> _change({String? remove}) async {
    if (!_canPublish || _busy) return;
    final author = widget.author;
    final picker = widget.picker ?? MethodChannelMediaPickerService();
    String? imported;
    setState(() => _busy = true);
    try {
      if (remove == null) {
        imported = await picker.pickImage();
        if (imported == null || !mounted || widget.author != author) {
          return;
        }
      }
      if (!mounted) {
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(remove == null ? 'Publish photo?' : 'Delete this post?'),
          content: remove == null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Image.file(
                        File(imported!),
                        cacheWidth: 640,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Accepted connections can see this photo when your profile is public.',
                    ),
                  ],
                )
              : const Text(
                  'This permanently removes the photo from your posts.',
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(remove == null ? 'Publish' : 'Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true ||
          !mounted ||
          author != widget.author ||
          !_canPublish) {
        return;
      }
      final bucket = _client.storage.from('profile-posts');
      if (remove != null) {
        await bucket.remove([remove]);
      } else {
        final file = File(imported!);
        if (await file.length() > MediaPickerService.maxFileBytes) {
          throw const FormatException();
        }
        final extension = file.path.split('.').last.toLowerCase();
        final ext = extension == 'jpeg' ? 'jpg' : extension;
        if (!['png', 'jpg', 'webp'].contains(ext)) {
          throw const FormatException();
        }
        await bucket.upload(
          '$author/${const Uuid().v4()}.$ext',
          file,
          fileOptions: FileOptions(
            contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext',
          ),
        );
      }
      if (mounted && widget.author == author) {
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update posts. Check your connection and retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted && widget.author == author) {
        setState(() => _busy = false);
      }
      final temporary = imported;
      if (temporary != null) {
        try {
          await picker.deleteMedia(temporary);
        } catch (_) {}
      }
    }
  }

  Widget _photo(String path) {
    if (_downloads.length >= 5 && !_downloads.containsKey(path)) {
      _downloads.remove(_downloads.keys.first);
    }
    final bytes = _downloads.putIfAbsent(
      path,
      () => _client.storage.from('profile-posts').download(path),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        FutureBuilder<Uint8List>(
          future: bytes,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Icon(Icons.broken_image_outlined);
            }
            if (!snapshot.hasData) {
              return const ShimmerBlock();
            }
            final data = snapshot.data!;
            return InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => Dialog(
                  child: InteractiveViewer(
                    child: Image.memory(
                      data,
                      cacheWidth: 1600,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              child: Image.memory(
                data,
                cacheWidth: 360,
                fit: BoxFit.cover,
              ),
            );
          },
        ),
        if (_canPublish)
          Positioned(
            top: 4,
            right: 4,
            child: IconButton.filled(
              tooltip: 'Delete photo post',
              onPressed: _busy ? null : () => _change(remove: path),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Posts',
                  style: TextStyle(
                    fontFamily: 'NexoraEditorial',
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_canPublish)
                TextButton.icon(
                  onPressed: _busy ? null : () => _change(),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Photo'),
                ),
              if (_ready)
                IconButton(
                  onPressed: _busy ? null : _load,
                  tooltip: 'Refresh posts',
                  icon: const Icon(Icons.refresh),
                ),
            ],
          ),
          if (_busy) const ShimmerBlock(),
          if (!_ready)
            const Text('Posts need a linked online profile.')
          else if (_failed)
            const Text('Some posts could not load. Refresh to retry.')
          else if (!_busy && _photos.isEmpty && _opportunities.isEmpty)
            Text(
              widget.own
                  ? 'Publish a photo or post an opportunity in Explore.'
                  : 'No posts yet.',
            ),
          if (_photos.isNotEmpty)
            SizedBox(
              height: 162,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) => SizedBox(
                  width: 138,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _photo(_photos[index]),
                  ),
                ),
              ),
            ),
          for (final post in _opportunities)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(post['title'] as String),
              subtitle: Text(post['kind'] == 'offer' ? 'I offer' : 'I need'),
              expandedAlignment: Alignment.centerLeft,
              children: [Text(post['description'] as String)],
            ),
        ],
      ),
    );
  }
}
