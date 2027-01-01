import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/storage/offline_bundle.dart';
import '../../../core/supabase/supabase_profile_sync.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/network_models.dart';

/// A paired phone authenticates a Bluetooth link, not a NEXORA account.
/// Never associate a received card or send posts without explicit review.
class OfflineExchange extends StatelessWidget {
  const OfflineExchange({
    super.key,
    required this.me,
    required this.peer,
    required this.repository,
    required this.onSaved,
  });

  final UserProfile me;
  final ConnectionMember peer;
  final NetworkRepository repository;
  final VoidCallback onSaved;

  bool get _allowed =>
      me.id.isNotEmpty &&
      me.id != peer.id &&
      !repository.blockedUserIds.contains(peer.id) &&
      repository.memberById(peer.id)?.status == ConnectionStatus.accepted;

  @override
  Widget build(BuildContext context) {
    if (!_allowed) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.bluetooth_connected),
        title: const Text('Exchange offline'),
        subtitle: const Text('Share a profile and posts over Bluetooth'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          if (!_allowed) return;
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => _ExchangePage(this)),
          );
          if (!context.mounted || result == null || !_allowed) return;
          if (result) onSaved();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result ? 'Saved on this phone.' : 'Sent for review.',
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ExchangePage extends StatefulWidget {
  const _ExchangePage(this.exchange);

  final OfflineExchange exchange;

  @override
  State<_ExchangePage> createState() => _ExchangePageState();
}

class _ExchangePageState extends State<_ExchangePage> {
  static const _channel = MethodChannel('com.nexora.app/exchange');
  late final StreamSubscription<void> _changes;
  OfflineExchange get _exchange => widget.exchange;

  final Map<String, String> _devices = {};
  String? _id;
  bool _verified = false;
  List<Uint8List> _thumbnails = [];
  bool _posts = false;
  bool _revoked = false;
  bool _transferring = false;
  String? _busy;
  String? _error;
  OfflineBundle? _preview;
  Uint8List? _outgoing;

  bool get _allowed => mounted && !_revoked && _exchange._allowed;

  @override
  void initState() {
    super.initState();
    _changes = _exchange.repository.changes.listen((_) {
      if (!mounted || _exchange._allowed || _revoked) return;
      _cancel();
      setState(() {
        _revoked = true;
        _preview = null;
        _outgoing = null;
      });
    });
    _refresh();
  }

  Future<void> _cancel() async {
    if (!_transferring) return;
    _transferring = false;
    try {
      await _channel.invokeMethod<void>('cancel');
    } catch (_) {
      // Closing the page still discards any late result.
    }
  }

  @override
  void dispose() {
    _changes.cancel();
    _cancel();
    super.dispose();
  }

  Future<void> _run(String label, Future<void> Function() work) async {
    if (!_allowed || _busy != null) return;
    setState(() {
      _busy = label;
      _error = null;
    });
    try {
      await work();
    } on FormatException {
      _error = 'Cannot use this card. Check the profile and try again.';
    } on PlatformException catch (e) {
      _error = switch (e.code) {
        'permission' => 'Allow Nearby devices in Android app settings.',
        'bluetooth_off' => 'Turn on Bluetooth and refresh the phone list.',
        'unpaired' => 'Refresh the list and select your paired phone again.',
        'timeout' => 'Timed out. Choose Receive on the other phone first.',
        _ => 'Check Bluetooth and pairing. Tap Receive before sending.',
      };
    } catch (_) {
      _error = 'Exchange unavailable. Check pairing and retry.';
    } finally {
      // A transfer consumes its one-time paired phone selection.
      if (_transferring && _error != null) {
        _devices.clear();
        _id = null;
        _verified = false;
        _preview = null;
        _outgoing = null;
      }
      _transferring = false;
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _refresh() => _run('Looking for paired phones…', () async {
        _devices.clear();
        _id = null;
        _verified = false;
        final rows = await _channel.invokeListMethod<dynamic>('devices');
        for (final row in rows ?? const []) {
          if (row case {'id': final String id, 'name': final String name}) {
            if (id.isNotEmpty && name.trim().isNotEmpty) {
              _devices[id] = name.trim();
            }
          }
        }
      });

  Future<void> _review(bool send) => _run(
        send ? 'Preparing your card…' : 'Waiting for sender…',
        () async {
          if (!_verified || _id == null) return;
          Uint8List? bytes;
          if (send) {
            if (!_exchange.me.isPublic) return;
            bytes = await OfflineBundle.create(
              _exchange.me,
              includePosts: _posts,
            );
          } else {
            _transferring = true;
            bytes =
                await _channel.invokeMethod<Uint8List>('receive', {'id': _id});
          }
          if (!_allowed) return;
          if (bytes == null ||
              bytes.isEmpty ||
              bytes.length > OfflineBundle.maxBytes) {
            throw const FormatException();
          }
          final bundle = OfflineBundle.decode(bytes);
          final peer = _exchange.peer;
          if (!send) {
            final profile = bundle.profile;
            final matches = isValidUuid(peer.id)
                ? profile.id.toLowerCase() == peer.id.toLowerCase()
                : peer.handle.isNotEmpty
                    ? peer.handle.toLowerCase().replaceFirst('@', '') ==
                        profile.effectiveHandle
                    : peer.displayName.trim() == profile.displayName.trim();
            if (!matches || profile.id == _exchange.me.id) {
              _error = 'This card does not match your connection.';
              return;
            }
          }
          final thumbnails = <Uint8List>[];
          for (final photo in bundle.photos) {
            final safe = await OfflineVault.thumbnail(photo);
            if (!_allowed) return;
            if (safe == null) throw const FormatException();
            thumbnails.add(safe);
          }
          _thumbnails = thumbnails;
          _preview = bundle;
          _outgoing = send ? bytes : null;
        },
      );

  Future<void> _confirm() => _run(
        _outgoing == null ? 'Saving on this phone…' : 'Sending…',
        () async {
          final preview = _preview;
          if (preview == null || !_verified || _id == null) return;
          final saving = _outgoing == null;
          if (saving) {
            await OfflineBundle.save(
              _exchange.me.id,
              _exchange.peer.id,
              preview,
            );
          } else {
            _transferring = true;
            final sent = await _channel.invokeMethod<bool>(
              'send',
              {'id': _id, 'bytes': _outgoing},
            );
            if (sent != true) throw StateError('Transfer failed');
          }
          if (mounted && _allowed) Navigator.pop(context, saving);
        },
      );

  @override
  Widget build(BuildContext context) {
    final peer = _exchange.peer.displayName;
    final preview = _preview;
    final device = _devices[_id];
    final sending = _outgoing != null;
    final ambiguous = device != null &&
        _devices.values.where((name) => name == device).length > 1;
    return Scaffold(
      appBar: AppBar(title: const Text('Exchange offline')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!_allowed)
              const Text('This connection is no longer available.')
            else ...[
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (_busy != null) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
                Text(_busy!),
                if (_transferring)
                  TextButton(
                    onPressed: () {
                      _revoked = true;
                      _cancel();
                      Navigator.pop(context);
                    },
                    child: const Text('Cancel transfer'),
                  ),
              ] else if (preview != null) ...[
                Text(
                  sending ? 'Share with $peer on $device?' : 'From $device',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  '${preview.profile.displayName} · @${preview.profile.effectiveHandle}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (preview.profile.headline.isNotEmpty)
                  Text(preview.profile.headline),
                if (preview.profile.bio.isNotEmpty) Text(preview.profile.bio),
                const SizedBox(height: 12),
                Text(
                  '${preview.profile.skills.length} skills · '
                  '${preview.profile.projects.length} projects · '
                  '${preview.profile.socialLinks.length} links · '
                  '${preview.photos.length} photo posts',
                ),
                if (sending && _posts && preview.photos.isEmpty)
                  const Text(
                    'No saved photo posts. Only the profile will be sent.',
                  ),
                if (preview.photos.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final photo in _thumbnails)
                        Image.memory(
                          photo,
                          width: 78,
                          height: 78,
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                    ],
                  ),
                const SizedBox(height: 16),
                Text(
                  sending
                      ? 'Your visible profile details and the posts shown here will be copied to their phone. Ask them to tap Receive now.'
                      : 'Confirm this is $peer in person before saving. Bluetooth cannot verify their NEXORA account.',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _confirm,
                  child: Text(sending ? 'Send now' : 'Save offline'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Discard'),
                ),
              ] else ...[
                const Text(
                  'Pair your phones in Android Bluetooth settings. Open this page on both phones. The recipient taps Receive first.',
                ),
                const SizedBox(height: 14),
                if (_devices.isEmpty)
                  const Text('No paired phones found.')
                else
                  DropdownButtonFormField<String>(
                    value: _id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Paired phone',
                    ),
                    items: [
                      for (final entry in _devices.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(
                            entry.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) => setState(() {
                      _id = id;
                      _verified = false;
                    }),
                  ),
                TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh phones'),
                ),
                if (ambiguous)
                  const Text('Duplicate names. Rename the phone and refresh.')
                else if (device != null) ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'I checked with $peer that $device is their phone',
                    ),
                    value: _verified,
                    onChanged: (value) =>
                        setState(() => _verified = value == true),
                  ),
                  if (_exchange.me.isPublic) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include up to 3 recent photo posts'),
                      subtitle:
                          const Text('Only posts saved from your profile'),
                      value: _posts,
                      onChanged: (value) => setState(() => _posts = value),
                    ),
                    FilledButton(
                      onPressed: _verified ? () => _review(true) : null,
                      child: const Text('Review before sending'),
                    ),
                  ] else
                    const Text('Your private profile cannot be sent.'),
                  OutlinedButton(
                    onPressed: _verified ? () => _review(false) : null,
                    child: const Text('Receive'),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
