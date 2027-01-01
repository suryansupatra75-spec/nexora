import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../network/domain/network_models.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_photo_view.dart';

/// Both phones use the regular connection protocol. Waiting and completion
/// derive from the peer's live record, never from a timer or the tap itself.
Future<void> showDigitalHandshake({
  required BuildContext context,
  required NetworkRepository repository,
  required UserProfile profile,
  required VoidCallback? onConfirm,
  String? thumbnail,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.palette.bgSurface,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: StreamBuilder<void>(
          stream: repository.changes,
          builder: (context, _) {
            final member = repository.memberById(profile.id);
            final unavailable =
                repository.blockedUserIds.contains(profile.id) ||
                    member?.status == ConnectionStatus.rejected;
            final connected = member?.status == ConnectionStatus.accepted;
            final waiting = member != null &&
                member.status == ConnectionStatus.pending &&
                !member.isIncoming;
            final incoming = member != null &&
                member.status == ConnectionStatus.pending &&
                member.isIncoming;
            final canConfirm =
                !unavailable && !connected && !waiting && onConfirm != null;
            final message = switch (member?.status) {
              _ when unavailable => 'This handshake is unavailable.',
              ConnectionStatus.accepted =>
                'Connected! You can now message each other.',
              ConnectionStatus.pending when waiting =>
                'Waiting for a reply. You can close this screen and check Network later.',
              ConnectionStatus.pending =>
                'They want to connect. Confirm to add each other to your networks.',
              _ =>
                'Send a connection request. You’ll connect once both of you agree.',
            };
            final colors = context.palette;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Digital handshake',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: colors.primarySoft,
                      foregroundColor: colors.primary,
                      child: const Text('You'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        transitionBuilder: (child, progress) =>
                            ScaleTransition(scale: progress, child: child),
                        child: Icon(
                          unavailable
                              ? Icons.block_rounded
                              : connected
                                  ? Icons.handshake_rounded
                                  : waiting
                                      ? Icons.schedule_rounded
                                      : Icons.waving_hand_rounded,
                          key: ValueKey(message),
                          color: colors.primary,
                          size: 34,
                        ),
                      ),
                    ),
                    ProfileAvatar(
                      name: profile.displayName,
                      source: profile.avatarUrl,
                      thumbnail: thumbnail,
                      size: 54,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  profile.displayName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                ),
                const SizedBox(height: 20),
                if (canConfirm)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.handshake_rounded),
                      label: Text(
                        incoming ? 'Confirm handshake' : 'Send handshake',
                      ),
                      onPressed: () {
                        final live = repository.memberById(profile.id);
                        if (repository.blockedUserIds.contains(profile.id) ||
                            live?.status != member?.status ||
                            live?.isIncoming != member?.isIncoming) {
                          return;
                        }
                        onConfirm();
                      },
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(canConfirm ? 'Cancel' : 'Close'),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
