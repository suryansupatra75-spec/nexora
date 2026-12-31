import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/widgets/micro_motion.dart';

import '../../core/ble/ble_service.dart';
import '../../core/config/supabase_config.dart';
import '../../core/supabase/supabase_profile_sync.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../network/data/hybrid_delivery.dart';
import '../network/data/in_memory_network_repository.dart';
import '../network/domain/network_models.dart';
import '../network/presentation/safety_sheet.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/profile_photo_view.dart';
import 'chat_attachment.dart';

/// 1:1 private chat thread matching Stitch (`NEXORA - Chat Thread`).
/// Intentionally renders without the bottom navigation bar.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.member,
    required this.currentUserId,
    required this.networkRepository,
    this.bleService,
    this.currentProfile,
  });

  final ConnectionMember member;
  final String currentUserId;
  final NetworkRepository networkRepository;
  final BleService? bleService;
  final UserProfile? currentProfile;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _composerController = TextEditingController();
  final Map<String, String> _deliveryStatus = {};
  StreamSubscription<void>? _sub;
  String? _error;
  bool _sending = false;
  bool _choosing = false;
  bool _nearbyShare = false;
  String? _latest;
  String? _revealing;

  ConnectionMember get _liveMember =>
      widget.networkRepository.memberById(widget.member.id) ?? widget.member;

  @override
  void initState() {
    super.initState();
    final history = widget.networkRepository.messagesWith(widget.member.id);
    if (history.isNotEmpty) _latest = history.last.id;
    widget.networkRepository.markConversationRead(widget.member.id);
    _sub = widget.networkRepository.changes.listen((_) {
      if (!mounted) return;
      if (widget.networkRepository.unreadCountFrom(widget.member.id) > 0) {
        widget.networkRepository.markConversationRead(widget.member.id);
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _composerController.dispose();
    super.dispose();
  }

  static String _statusLabelFor(String status) {
    return switch (status) {
      'sending' => 'Sending…',
      'delivered' => 'Sent · Bluetooth',
      'delivered_online' => 'Sent · Online',
      'paused' => 'Turn on Discovery or connect online',
      'offline' => 'Saved locally · Offline',
      'failed' => 'Saved locally · Failed',
      _ => '',
    };
  }

  Future<void> _attach() async {
    if (_sending || _choosing) return;
    FocusScope.of(context).unfocus();
    _choosing = true;
    final FileRoute? route;
    try {
      route = await chooseFileRoute(context);
    } finally {
      _choosing = false;
    }
    if (!mounted ||
        route == null ||
        _sending ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final repo = widget.networkRepository;
      if (repo.blockedUserIds.contains(widget.member.id) ||
          repo.statusForMember(widget.member.id) != ConnectionStatus.accepted) {
        setState(() => _error = 'Connect before sharing files.');
        return;
      }
      if (route == FileRoute.nearby) {
        setState(() => _nearbyShare = true);
        if (!MediaQuery.disableAnimationsOf(context)) {
          await Future<void>.delayed(const Duration(milliseconds: 360));
        }
        if (!mounted ||
            ModalRoute.of(context)?.isCurrent != true ||
            repo.blockedUserIds.contains(widget.member.id)) return;
        await openQuickShare();
        return;
      }
      if (!SupabaseConfig.isInitialized) throw const FormatException();
      final recipient = await resolveRecipient(_liveMember);
      if (recipient == null) throw const FormatException();
      if (!mounted) return;
      final file =
          await ChatAttachment.pick(context, widget.currentUserId, recipient);
      if (file == null || !mounted) return;
      final message = await widget.networkRepository.sendMessage(
        currentUserId: widget.currentUserId,
        recipientId: widget.member.id,
        body: file.body,
      );
      await _deliver(message);
    } on FormatException {
      if (mounted) {
        setState(
          () => _error = 'Files require an online, confirmed connection.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = route == FileRoute.nearby
              ? 'Could not open Android sharing. Try another local file.'
              : 'Could not share file. Check internet and choose a photo, PDF, DOCX or TXT up to 5 MB.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _nearbyShare = false;
        });
      }
    }
  }

  Future<void> _deliver(DirectMessage message) async {
    if (!mounted ||
        widget.networkRepository.blockedUserIds.contains(widget.member.id)) {
      return;
    }
    setState(() => _deliveryStatus[message.id] = 'sending');
    final repo = widget.networkRepository;
    final status = await deliverMessage(
      message: message,
      member: _liveMember,
      ble: widget.bleService,
      profile: widget.currentProfile,
    );
    if (repo is InMemoryNetworkRepository) {
      repo.recordDelivery(message.id, status);
    }
    if (mounted) setState(() => _deliveryStatus[message.id] = status);
  }

  Future<void> _retry(DirectMessage message) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _deliver(message);
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _nearbyShare = false;
        });
      }
    }
  }

  Future<void> _send() async {
    final text = _composerController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final sent = await widget.networkRepository.sendMessage(
        currentUserId: widget.currentUserId,
        recipientId: widget.member.id,
        body: text,
      );
      if (!mounted) return;
      if (_composerController.text.trim() == text) _composerController.clear();
      await _deliver(sent);
    } on NetworkFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send message right now.');
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _nearbyShare = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = _liveMember;
    final isBlocked = widget.networkRepository.blockedUserIds.contains(
      member.id,
    );
    final messages = widget.networkRepository.messagesWith(member.id);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.palette.bgSurface,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: context.palette.borderSubtle)),
        title: Row(
          children: [
            ProfileAvatar(
              name: member.displayName,
              source: member.avatarUrl,
              size: 36,
              fontSize: 14,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Connected via NEXORA',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Safety options',
            onPressed: () async {
              final blocked = await showSafetyActionSheet(
                context: context,
                member: member,
                repository: widget.networkRepository,
              );
              if (blocked && context.mounted) {
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.more_vert_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!isBlocked &&
              !isValidUuid(member.id) &&
              member.ephemeralId.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: context.palette.warning.withOpacity(0.12),
              child: Text(
                'Turn on Discovery on both phones for nearby Bluetooth chat.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.warning,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          Expanded(
            child: isBlocked
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: NexoraStateCard(
                        icon: Icons.block_rounded,
                        title: 'User blocked',
                        message:
                            'You cannot send or receive messages with this user.',
                        accentColor: context.palette.error,
                      ),
                    ),
                  )
                : messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 40,
                                color: context.palette.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Say hello and start a meaningful conversation.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'NexoraEditorial',
                                  color: context.palette.textPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final msg = messages[messages.length - 1 - index];
                          final file = ChatAttachment.parse(msg.body);
                          final isMine = msg.senderId == widget.currentUserId;
                          final statusKey = isMine
                              ? (_deliveryStatus[msg.id] ?? msg.delivery)
                              : '';
                          final statusLabel = _statusLabelFor(statusKey);
                          if (index == 0 && _latest != msg.id) {
                            _latest = msg.id;
                            _revealing = msg.id;
                          }
                          return Reveal(
                            key: ValueKey(msg.id),
                            active: _revealing == msg.id && index == 0,
                            from: Offset(isMine ? .09 : -.09, .15),
                            child: Align(
                              alignment: isMine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: isMine
                                    ? CrossAxisAlignment.end
                                    : CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    margin: EdgeInsets.only(
                                      bottom: statusLabel.isNotEmpty ? 2 : 10,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    constraints: const BoxConstraints(
                                      maxWidth: 280,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMine
                                          ? context.palette.primary
                                          : context.palette.bgSurface,
                                      borderRadius: BorderRadius.only(
                                        topLeft: const Radius.circular(16),
                                        topRight: const Radius.circular(16),
                                        bottomLeft:
                                            Radius.circular(isMine ? 16 : 4),
                                        bottomRight:
                                            Radius.circular(isMine ? 4 : 16),
                                      ),
                                      border: isMine
                                          ? null
                                          : Border.all(
                                              color:
                                                  context.palette.borderSubtle,
                                            ),
                                    ),
                                    child: file != null
                                        ? AttachmentBubble(
                                            file: file,
                                            color: isMine
                                                ? context.palette.bgSurface
                                                : context.palette.textPrimary,
                                          )
                                        : Text(
                                            msg.body,
                                            style: TextStyle(
                                              color: isMine
                                                  ? context.palette.bgSurface
                                                  : context.palette.textPrimary,
                                              fontSize: 15,
                                              height: 1.42,
                                            ),
                                          ),
                                  ),
                                  if (const ['failed', 'offline', 'paused']
                                      .contains(statusKey))
                                    TextButton.icon(
                                      onPressed:
                                          _sending ? null : () => _retry(msg),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Retry send'),
                                    ),
                                  if (statusLabel.isNotEmpty)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          color: (statusKey == 'delivered' ||
                                                  statusKey ==
                                                      'delivered_online')
                                              ? context.palette.textMuted
                                              : context.palette.warning,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          if (_nearbyShare)
            const NearbyHandoff()
          else if (_sending)
            const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                _error!,
                style: TextStyle(color: context.palette.error, fontSize: 12),
              ),
            ),
          if (!isBlocked)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
              decoration: BoxDecoration(
                color: context.palette.bgSurface,
                border: Border(
                  top: BorderSide(color: context.palette.borderSubtle),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Attach photo or document',
                      onPressed: _sending ? null : _attach,
                      icon: const Icon(Icons.attach_file_rounded),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _composerController,
                        maxLength: 2000,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Message...',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PressFeedback(
                      child: IconButton.filled(
                        onPressed: _sending ? null : _send,
                        style: IconButton.styleFrom(
                          backgroundColor: context.palette.primary,
                          foregroundColor: context.palette.bgSurface,
                          minimumSize: const Size(48, 48),
                        ),
                        icon: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(scale: animation, child: child),
                          child: _sending
                              ? const Icon(
                                  Icons.more_horiz,
                                  key: ValueKey('working'),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  key: ValueKey('ready'),
                                ),
                        ),
                      ),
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
