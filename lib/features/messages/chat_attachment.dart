import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/supabase_config.dart';
import '../../core/supabase/supabase_profile_sync.dart';

const _channel = MethodChannel('com.nexora.app/chat_files');
const _types = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'application/pdf': 'pdf',
  'text/plain': 'txt',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
      'docx',
};
const _limit = 5 * 1024 * 1024;

enum FileRoute { nearby, online }

Future<FileRoute?> chooseFileRoute(BuildContext context) async {
  if (Theme.of(context).platform == TargetPlatform.android) {
    bool? online;
    try {
      online = await _channel
          .invokeMethod<bool>('internetAvailable')
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // An unknown network state must still allow a manual choice.
    }
    if (!context.mounted) return null;
    if (online == false) return FileRoute.nearby;
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<FileRoute>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'Share a file',
                style: Theme.of(sheet).textTheme.headlineSmall,
              ),
            ),
            if (Theme.of(sheet).platform == TargetPlatform.android) ...[
              ListTile(
                leading: const Icon(Icons.nearby_share_rounded),
                title: const Text('Quick Share'),
                subtitle: const Text(
                  'Offline · Pick a local file, then choose Quick Share '
                  'and confirm the nearby device in Android. '
                  'The file stays out of chat history.',
                ),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () => Navigator.pop(sheet, FileRoute.nearby),
              ),
              const Divider(),
            ],
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('Send online'),
              subtitle: const Text(
                'Save in chat · Photo, PDF, DOCX or TXT up to 5 MB',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(sheet, FileRoute.online),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> openQuickShare() => _channel.invokeMethod<void>('quickShare');

class ChatAttachment {
  const ChatAttachment(this.path, this.name, this.mime, this.size);
  final String path;
  final String name;
  final String mime;
  final int size;
  bool get image => mime.startsWith('image/');
  String get label => '${image ? "Photo" : "Document"} · $name';
  String get body => 'nxfile:${jsonEncode([path, name, mime, size])}';

  static ChatAttachment? parse(String value) {
    if (!value.startsWith('nxfile:') || value.length > 2000) return null;
    try {
      final data = jsonDecode(value.substring(7)) as List;
      if (data.length != 4) return null;
      final file = ChatAttachment(
        data[0] as String,
        data[1] as String,
        data[2] as String,
        data[3] as int,
      );
      final parts = file.path.split('/');
      if (parts.length != 3 ||
          !parts.every((id) => id.length == 36 && isValidUuid(id)) ||
          !_types.containsKey(file.mime) ||
          file.size < 1 ||
          file.size > _limit ||
          file.name.length > 110 ||
          !RegExp(r'^[a-zA-Z0-9 _()-]+\.[a-z0-9]+$').hasMatch(file.name) ||
          !file.name.endsWith('.${_types[file.mime]}')) return null;
      return file;
    } catch (_) {
      return null;
    }
  }

  static Future<ChatAttachment?> pick(
    BuildContext context,
    String sender,
    String recipient,
  ) async {
    if (!isValidUuid(sender) ||
        !isValidUuid(recipient) ||
        sender == recipient) {
      throw const FormatException();
    }
    final picked = await _channel.invokeMapMethod<String, dynamic>('pick');
    if (picked == null || !context.mounted) return null;
    final bytes = picked['bytes'] as Uint8List;
    final mime = picked['mime'] as String;
    if (!_types.containsKey(mime) || bytes.isEmpty || bytes.length > _limit) {
      throw const FormatException();
    }
    final raw = (picked['name'] as String)
        .replaceFirst(RegExp(r'\.[^.]*$'), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9 _()-]'), '_')
        .trim();
    final stem = raw.isEmpty
        ? 'Attachment'
        : raw.substring(0, raw.length.clamp(0, 90).toInt());
    final file = ChatAttachment(
      '$sender/$recipient/${const Uuid().v4()}',
      '$stem.${_types[mime]}',
      mime,
      bytes.length,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send attachment?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (file.image)
              Image.memory(
                bytes,
                height: 140,
                cacheWidth: 480,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            Text(file.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            Text('${(bytes.length / 1024).ceil()} KB · Requires internet'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return null;
    final client = Supabase.instance.client;
    if (client.auth.currentUser?.id != sender) throw const FormatException();
    await client.storage
        .from('chat-files')
        .uploadBinary(
          file.path,
          bytes,
          fileOptions: FileOptions(contentType: mime),
        )
        .timeout(const Duration(seconds: 45));
    return file;
  }
}

class AttachmentBubble extends StatefulWidget {
  const AttachmentBubble({super.key, required this.file, required this.color});
  final ChatAttachment file;
  final Color color;
  @override
  State<AttachmentBubble> createState() => _AttachmentBubbleState();
}

class _AttachmentBubbleState extends State<AttachmentBubble> {
  bool _busy = false;
  Uint8List? _preview;
  Future<void> _open({bool save = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final file = widget.file;
    try {
      if (!SupabaseConfig.isInitialized) throw const FormatException();
      final bytes = _preview ??
          await Supabase.instance.client.storage
              .from('chat-files')
              .download(file.path)
              .timeout(const Duration(seconds: 45));
      if (!mounted) return;
      if (bytes.length != file.size) throw const FormatException();
      if (file.image && !save) {
        setState(() => _preview = bytes);
      } else {
        final saved = await _channel.invokeMethod<bool>(
          'save',
          {'name': file.name, 'bytes': bytes, 'mime': file.mime},
        );
        if (mounted && saved == true) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('File saved.')));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'File unavailable. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    return InkWell(
      onTap: _busy ? null : () => _open(save: _preview != null),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_preview != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                _preview!,
                cacheWidth: 640,
                height: 156,
                width: 228,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.broken_image_outlined,
                  color: widget.color,
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                file.image ? Icons.image_outlined : Icons.description_outlined,
                color: widget.color,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  file.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (_busy)
            const LinearProgressIndicator()
          else
            Text(
              '${(file.size / 1024).ceil()} KB · ${file.image && _preview == null ? "View photo" : "Save to device"}',
              style: TextStyle(color: widget.color, fontSize: 12),
            ),
        ],
      ),
    );
  }
}
