import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ble/ble_models.dart';
import '../../core/ble/ble_service.dart';
import '../../core/config/app_config.dart';
import '../../core/storage/local_store.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/nexora_logo.dart';
import '../../core/widgets/state_cards.dart';
import '../notifications/notifications_screen.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/public_profile_screen.dart';
import 'discovery_history_screen.dart';
import 'widgets/nearby_user_card.dart';

/// Optional backend resolver that turns rotating BLE tokens into public profiles.
/// Wire to Supabase `ble-ephemeral-token` (`action: "resolve"`) once configured.
typedef NearbyProfileResolver = Future<List<UserProfile>> Function(
  List<String> tokens,
);

/// Tab 1: Living Network (Nearby Radar).
/// Discovery starts OFF by default per Rule 8.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({
    super.key,
    required this.bleService,
    this.localStore,
    this.currentProfile,
    this.profileResolver,
  });

  final BleService bleService;
  final LocalStore? localStore;
  final UserProfile? currentProfile;
  final NearbyProfileResolver? profileResolver;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  static const List<String> _filters = [
    'All',
    'Developers',
    'Founders',
    'Designers',
    'Mentors',
  ];

  DiscoveryState _state = DiscoveryState.idle;
  String _selectedFilter = _filters.first;
  bool _busy = false;
  String? _error;

  final Map<String, NearbySignal> _signalsByToken = {};
  final Map<String, UserProfile> _resolvedById = {};
  bool _resolving = false;
  String? _resolveMessage;
  StreamSubscription<NearbySignal>? _signalSubscription;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _loadCachedSignals();
    _signalSubscription = widget.bleService.nearbySignals.listen(
      (signal) {
        if (!mounted || signal.ephemeralId.isEmpty) return;
        final existing = _signalsByToken[signal.ephemeralId];
        final merged = existing == null ? signal : existing.mergeWith(signal);
        final isNew = existing == null;
        final gainedPreview =
            existing != null && !existing.hasPreview && merged.hasPreview;
        _signalsByToken[signal.ephemeralId] = merged;
        if (isNew || gainedPreview) {
          setState(() {});
          _persistSignals();
          if (!merged.hasPreview) {
            _resolveNearbyProfiles();
          }
        }
      },
      onError: (_) {
        // Ignore transient platform stream errors; status banner handles state.
      },
    );
  }

  Future<void> _loadCachedSignals() async {
    final store = widget.localStore;
    if (store == null) return;
    final json = await store.readJson('nearby_cache');
    final rawList = json?['signals'];
    if (rawList is! List || !mounted) return;
    var loaded = false;
    for (final item in rawList) {
      if (item is Map) {
        final sig = NearbySignal.fromMap(item);
        if (sig.ephemeralId.isNotEmpty) {
          _signalsByToken[sig.ephemeralId] = sig;
          loaded = true;
        }
      }
    }
    if (loaded && mounted) setState(() {});
  }

  Future<void> _persistSignals() async {
    final store = widget.localStore;
    if (store == null) return;
    final list =
        _signalsByToken.values.take(30).map((s) => s.toJson()).toList();
    await store.writeJson('nearby_cache', {'signals': list});
  }

  String _formatSeenDate(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final mo = local.month.toString().padLeft(2, '0');
    final da = local.day.toString().padLeft(2, '0');
    return 'Seen $da/$mo $hh:$mm · Nearby';
  }

  Future<void> _resolveNearbyProfiles() async {
    final resolver = widget.profileResolver;
    if (resolver == null) {
      if (!AppConfig.hasSupabaseConfig && mounted) {
        setState(() {
          _resolving = false;
          _resolveMessage =
              'Backend not connected yet. Configure Supabase to load profiles.';
        });
      }
      return;
    }
    if (_resolving || _signalsByToken.isEmpty) return;
    setState(() {
      _resolving = true;
      _resolveMessage = null;
    });
    try {
      final profiles = await resolver(_signalsByToken.keys.toList());
      if (!mounted) return;
      setState(() {
        for (final p in profiles) {
          _resolvedById[p.id] = p;
        }
        _resolveMessage = profiles.isEmpty
            ? 'Waiting for verified nearby profiles to appear.'
            : null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _resolveMessage = 'Could not load nearby profiles. Tap retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  @override
  void dispose() {
    _signalSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final status = await widget.bleService.getStatus();
      if (mounted) {
        setState(() {
          _state = status;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _state = DiscoveryState.idle;
        });
      }
    }
  }

  Future<void> _toggleDiscovery() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = _state == DiscoveryState.active
          ? await widget.bleService.pauseDiscovery()
          : await widget.bleService.startDiscovery(
              ephemeralId: generateRotatingHexToken(),
              publicPreview: widget.currentProfile?.toBlePreview(),
            );
      if (mounted) setState(() => _state = next);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to update discovery state right now.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopDiscovery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final next = await widget.bleService.stopDiscovery();
      if (mounted) {
        setState(() {
          _state = next;
          _signalsByToken.clear();
          _resolvedById.clear();
          _resolveMessage = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _state == DiscoveryState.active;
    final statusColor = switch (_state) {
      DiscoveryState.active => NexoraColors.success,
      DiscoveryState.paused => NexoraColors.warning,
      DiscoveryState.permissionDenied ||
      DiscoveryState.bluetoothOff =>
        NexoraColors.warning,
      _ => NexoraColors.textMuted,
    };
    final statusLabel = switch (_state) {
      DiscoveryState.active => 'Discovery Active · BLE Nearby',
      DiscoveryState.paused => 'Discovery Paused',
      DiscoveryState.unsupported => 'BLE Unavailable',
      DiscoveryState.permissionDenied => 'Permission Required',
      DiscoveryState.bluetoothOff => 'Bluetooth is Off',
      DiscoveryState.idle => 'Discovery Off (Default)',
    };

    final signals = _signalsByToken.values.toList()
      ..sort((a, b) => b.seenAt.compareTo(a.seenAt));

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            NexoraLogo(size: 26),
            SizedBox(width: 10),
            Text(
              'NEXORA',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                fontSize: 18,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Recently seen',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DiscoveryHistoryScreen(
                    initialSignals: _signalsByToken.values.toList(),
                    onClearHistory: () async {
                      await widget.localStore?.delete('nearby_cache');
                      if (mounted) {
                        setState(() {
                          _signalsByToken.clear();
                          _resolvedById.clear();
                        });
                      }
                    },
                  ),
                ),
              );
            },
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NotificationsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: statusColor.withOpacity(0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: 148,
                    height: 148,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: NexoraColors.primary.withOpacity(0.28),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: NexoraColors.secondary.withOpacity(0.35),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const NexoraLogo(size: 36),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Uses rotating temporary IDs. No personal info broadcast.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: NexoraColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : _toggleDiscovery,
                          icon: Icon(
                            isActive
                                ? Icons.pause_rounded
                                : Icons.radar_rounded,
                          ),
                          label: Text(
                            isActive ? 'Pause Discovery' : 'Start Discovery',
                          ),
                        ),
                      ),
                      if (_state == DiscoveryState.active ||
                          _state == DiscoveryState.paused) ...[
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: _busy ? null : _stopDiscovery,
                          child: const Text('Stop'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_state == DiscoveryState.permissionDenied) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.bluetooth_disabled_rounded,
              title: 'Bluetooth permission required',
              message:
                  'Allow Nearby Devices permission in Android settings to discover participating people nearby.',
              accentColor: NexoraColors.warning,
              actionLabel: 'Open Settings',
              onAction: widget.bleService.openAppSettings,
            ),
          ],
          if (_state == DiscoveryState.bluetoothOff) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.bluetooth_disabled_rounded,
              title: 'Bluetooth is turned off',
              message:
                  'Turn on Bluetooth on your device and retry to start opt-in nearby discovery.',
              accentColor: NexoraColors.warning,
              actionLabel: 'Retry',
              onAction: _toggleDiscovery,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.error_outline_rounded,
              title: 'Discovery error',
              message: _error!,
              accentColor: NexoraColors.error,
              actionLabel: 'Retry',
              onAction: _loadStatus,
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final filter = _filters[index];
                final selected = filter == _selectedFilter;
                return ChoiceChip(
                  label: Text(filter),
                  selected: selected,
                  selectedColor: NexoraColors.primary.withOpacity(0.22),
                  onSelected: (_) => setState(() => _selectedFilter = filter),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Nearby People',
            style: TextStyle(
              color: NexoraColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          if (signals.isEmpty)
            const NexoraStateCard(
              icon: Icons.bluetooth_searching_rounded,
              title: 'No people nearby yet',
              message:
                  'Nearby signals appear here once participating devices opt in. Profiles are verified via rotating temporary IDs.',
            )
          else if (_resolvedById.isNotEmpty)
            ..._resolvedById.values.map(
              (profile) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NearbyUserCard(
                  profile: profile,
                  onViewProfile: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PublicProfileScreen(profile: profile),
                      ),
                    );
                  },
                ),
              ),
            )
          else if (_signalsByToken.values.any((s) => s.hasPreview))
            ...signals.where((s) => s.hasPreview).map((sig) {
              final profile = UserProfile(
                id: sig.ephemeralId,
                displayName: sig.displayName,
                headline: sig.headline,
                skills: sig.skills,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NearbyUserCard(
                      profile: profile,
                      onViewProfile: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PublicProfileScreen(profile: profile),
                          ),
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 4),
                      child: Text(
                        _formatSeenDate(sig.seenAt),
                        style: const TextStyle(
                          color: NexoraColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            })
          else if (_resolving)
            const Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: NexoraColors.bgSurfaceElevated,
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                title: Text(
                  'Verifying nearby profile...',
                  style: TextStyle(
                    color: NexoraColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Seen recently · Nearby',
                  style: TextStyle(
                    color: NexoraColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            NexoraStateCard(
              icon: Icons.bluetooth_connected_rounded,
              title: '${signals.length} nearby device(s) detected',
              message: _resolveMessage ??
                  'Raw BLE IDs stay hidden for privacy until verified.',
              actionLabel: 'Retry',
              onAction: _resolveNearbyProfiles,
            ),
        ],
      ),
    );
  }
}
