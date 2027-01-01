import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/widgets/micro_motion.dart';

import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../messages/chat_screen.dart';
import '../nearby/widgets/nearby_user_card.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/profile_photo_view.dart';
import '../profile/presentation/public_profile_screen.dart';
import 'domain/network_models.dart';
import 'presentation/connection_details_screen.dart';
import 'presentation/connection_memory.dart';
import 'presentation/safety_sheet.dart';

/// Tab 3: Network — Requests & Accepted Connections.
class NetworkScreen extends StatefulWidget {
  const NetworkScreen({
    super.key,
    required this.currentUserId,
    required this.networkRepository,
    this.bleService,
    this.currentProfile,
    this.sectionRequestNonce,
    this.requestedShowRequests,
  });

  final String currentUserId;
  final NetworkRepository networkRepository;
  final BleService? bleService;
  final UserProfile? currentProfile;
  final int? sectionRequestNonce;
  final bool? requestedShowRequests;

  @override
  State<NetworkScreen> createState() => _NetworkScreenState();
}

class _NetworkScreenState extends State<NetworkScreen> {
  final _searchController = TextEditingController();
  final Set<String> _busyMemberIds = {};
  bool _showRequests = true;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    if (widget.requestedShowRequests != null) {
      _showRequests = widget.requestedShowRequests!;
    }
    _sub = widget.networkRepository.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant NetworkScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sectionRequestNonce != oldWidget.sectionRequestNonce &&
        widget.requestedShowRequests != null) {
      _showRequests = widget.requestedShowRequests!;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message), action: action));
  }

  void _openDetails(ConnectionMember member) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConnectionDetailsScreen(
          member: member,
          currentUserId: widget.currentUserId,
          networkRepository: widget.networkRepository,
          bleService: widget.bleService,
          currentProfile: widget.currentProfile,
        ),
      ),
    );
  }

  void _openRequestProfile(ConnectionMember member) {
    final latest = widget.networkRepository.memberById(member.id) ?? member;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StreamBuilder<void>(
          stream: widget.networkRepository.changes,
          builder: (ctx, _) {
            final live = widget.networkRepository.memberById(member.id);
            final current = live ?? latest;
            final profile = UserProfile(
              id: current.id,
              displayName: current.displayName,
              headline: current.headline,
              bio: current.bio,
              handle: current.handle,
              avatarUrl: current.avatarUrl,
              skills: current.skills,
              interests: current.interests,
            );
            final connState = live == null
                ? NearbyConnectionState.none
                : switch (live.status) {
                    ConnectionStatus.accepted =>
                      NearbyConnectionState.connected,
                    ConnectionStatus.pending => live.isIncoming
                        ? NearbyConnectionState.incoming
                        : NearbyConnectionState.pending,
                    _ => NearbyConnectionState.none,
                  };
            return PublicProfileScreen(
              profile: profile,
              connectionState: connState,
              onConnect: connState == NearbyConnectionState.incoming
                  ? () async {
                      final ok = await _accept(
                        current,
                        showViewAction: false,
                      );
                      if (ok && ctx.mounted) {
                        Navigator.of(ctx).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) => ConnectionDetailsScreen(
                              member: widget.networkRepository
                                      .memberById(member.id) ??
                                  current,
                              currentUserId: widget.currentUserId,
                              networkRepository: widget.networkRepository,
                              bleService: widget.bleService,
                              currentProfile: widget.currentProfile,
                            ),
                          ),
                        );
                      }
                    }
                  : null,
              onDecline: connState == NearbyConnectionState.incoming
                  ? () async {
                      final ok = await _decline(current);
                      if (ok && ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                    }
                  : null,
              onMessage: connState == NearbyConnectionState.connected
                  ? () {
                      Navigator.of(ctx).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => ChatScreen(
                            member: current,
                            currentUserId: widget.currentUserId,
                            networkRepository: widget.networkRepository,
                            bleService: widget.bleService,
                            currentProfile: widget.currentProfile,
                          ),
                        ),
                      );
                    }
                  : null,
            );
          },
        ),
      ),
    );
  }

  Future<bool> _accept(
    ConnectionMember member, {
    bool showViewAction = true,
  }) async {
    if (_busyMemberIds.contains(member.id)) return false;
    setState(() => _busyMemberIds.add(member.id));
    try {
      await widget.networkRepository.acceptRequest(member.id);
      if (mounted) {
        celebrateConnection(context);
        setState(() => _showRequests = false);
      }
      String outcome = 'peer_not_live';
      final ble = widget.bleService;
      final me = widget.currentProfile;
      if (ble != null && me != null && member.ephemeralId.isNotEmpty) {
        outcome = await ble.sendPeerAction(
          targetEphemeralId: member.ephemeralId,
          type: 'acc',
          displayName: me.displayName,
          headline: me.headline,
          handle: me.effectiveHandle,
        );
      }
      final msg = outcome == 'delivered' || ble == null
          ? 'Connected with ${member.displayName}!'
          : 'Accepted locally. Peer could not be notified nearby.';
      _showSnack(
        msg,
        action: showViewAction
            ? SnackBarAction(
                label: 'View',
                onPressed: () {
                  if (!mounted) return;
                  final next = widget.networkRepository.memberById(member.id);
                  if (next != null) _openDetails(next);
                },
              )
            : null,
      );
      return true;
    } on NetworkFailure catch (e) {
      _showSnack(e.message);
      return false;
    } catch (_) {
      _showSnack('Could not accept request right now.');
      return false;
    } finally {
      if (mounted) setState(() => _busyMemberIds.remove(member.id));
    }
  }

  Future<bool> _decline(ConnectionMember member) async {
    if (_busyMemberIds.contains(member.id)) return false;
    setState(() => _busyMemberIds.add(member.id));
    try {
      await widget.networkRepository.declineRequest(member.id);
      final ble = widget.bleService;
      final me = widget.currentProfile;
      if (ble != null && me != null && member.ephemeralId.isNotEmpty) {
        final outcome = await ble.sendPeerAction(
          targetEphemeralId: member.ephemeralId,
          type: 'dec',
          displayName: me.displayName,
        );
        if (outcome != 'delivered') {
          _showSnack('Declined locally. Peer could not be notified nearby.');
        }
      }
      return true;
    } on NetworkFailure catch (e) {
      _showSnack(e.message);
      return false;
    } catch (_) {
      _showSnack('Could not decline request right now.');
      return false;
    } finally {
      if (mounted) setState(() => _busyMemberIds.remove(member.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final requests = widget.networkRepository.pendingRequests
        .where(
          (m) => query.isEmpty || m.displayName.toLowerCase().contains(query),
        )
        .toList();
    final connections = widget.networkRepository.acceptedConnections
        .where(
          (m) => query.isEmpty || m.displayName.toLowerCase().contains(query),
        )
        .toList();

    return MemoryIndex(
      accountId: widget.currentUserId,
      builder: (notes) {
        final now = DateTime.now();
        final due = connections
            .where((member) => notes[member.id]?.isDue(now) ?? false)
            .toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Network')),
          body: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    color: context.palette.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your circle',
                              style: TextStyle(
                                color: context.palette.bgSurface,
                                fontFamily: 'NexoraPoster',
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                height: 1.05,
                                letterSpacing: -.9,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'People you meet. Connections you keep.',
                              style: TextStyle(
                                color: context.palette.bgSurface,
                                fontSize: 12,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        constraints: const BoxConstraints(minWidth: 68),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${widget.networkRepository.acceptedConnections.length}',
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontFamily: 'NexoraPoster',
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                                height: 1,
                                letterSpacing: -.8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Connected',
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    hintText: 'Search connections...',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: context.palette.bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.palette.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SegmentButton(
                          label: 'Requests (${requests.length})',
                          selected: _showRequests,
                          onTap: () => setState(() => _showRequests = true),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _SegmentButton(
                          label: 'Connections (${connections.length})',
                          selected: !_showRequests,
                          onTap: () => setState(() => _showRequests = false),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (due.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.event_available_rounded),
                      title: Text('Follow-ups due (${due.length})'),
                      children: [
                        for (final member in due)
                          ListTile(
                            title: Text(member.displayName),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _openDetails(member),
                          ),
                      ],
                    ),
                  ),
                ),
              _showRequests
                  ? _buildRequests(requests)
                  : _buildConnections(connections),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRequests(List<ConnectionMember> requests) {
    if (requests.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: NexoraStateCard(
          icon: Icons.hub_rounded,
          title: 'No pending requests',
          message:
              'New connection requests from nearby members or opportunities will appear here.',
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final member = requests[index];
        return Card(
          color: context.palette.bgSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: member.isIncoming
                  ? context.palette.primary.withOpacity(.36)
                  : context.palette.borderSubtle,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openRequestProfile(member),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProfileAvatar(
                        name: member.displayName,
                        source: member.avatarUrl,
                        size: 44,
                        fontSize: 16,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.displayName,
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                            if (member.headline.isNotEmpty)
                              Text(
                                member.headline,
                                style: TextStyle(
                                  color: context.palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (member.isIncoming)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _busyMemberIds.contains(member.id)
                                ? null
                                : () => _accept(member),
                            child: const Text('Accept'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busyMemberIds.contains(member.id)
                                ? null
                                : () => _decline(member),
                            child: const Text('Decline'),
                          ),
                        ),
                      ],
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: context.palette.bgSurfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.palette.borderSubtle),
                      ),
                      child: Text(
                        'Sent · Waiting for reply',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildConnections(List<ConnectionMember> connections) {
    if (connections.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: NexoraStateCard(
          icon: Icons.people_outline_rounded,
          title: 'No connections yet',
          message:
              'Accept a request or connect with people you meet to build your network.',
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: connections.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final member = connections[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 8,
          ),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ConnectionDetailsScreen(
                  member: member,
                  currentUserId: widget.currentUserId,
                  networkRepository: widget.networkRepository,
                  bleService: widget.bleService,
                  currentProfile: widget.currentProfile,
                ),
              ),
            );
          },
          leading: ProfileAvatar(
            name: member.displayName,
            source: member.avatarUrl,
            size: 40,
            fontSize: 15,
          ),
          title: Text(
            member.displayName,
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.15,
            ),
          ),
          subtitle: Text(
            member.headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 13,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Message',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChatScreen(
                        member: member,
                        currentUserId: widget.currentUserId,
                        networkRepository: widget.networkRepository,
                        bleService: widget.bleService,
                        currentProfile: widget.currentProfile,
                      ),
                    ),
                  );
                },
                icon: Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 20,
                  color: context.palette.primary,
                ),
              ),
              IconButton(
                tooltip: 'More options',
                onPressed: () async {
                  try {
                    await showSafetyActionSheet(
                      context: context,
                      member: member,
                      repository: widget.networkRepository,
                    );
                  } on NetworkFailure catch (e) {
                    _showSnack(e.message);
                  } catch (_) {
                    _showSnack('Action could not be completed.');
                  }
                },
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: context.palette.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? context.palette.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(color: context.palette.primary.withOpacity(0.42))
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? context.palette.bgSurface
                  : context.palette.textSecondary,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
