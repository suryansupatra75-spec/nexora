import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ble/ble_models.dart';
import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/nexora_logo.dart';
import '../../core/widgets/state_cards.dart';
import '../notifications/notifications_screen.dart';

/// Tab 1: Living Network (Nearby Radar).
/// Discovery starts OFF by default per Rule 8.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key, required this.bleService});

  final BleService bleService;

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
  StreamSubscription<NearbySignal>? _signalSubscription;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _signalSubscription = widget.bleService.nearbySignals.listen(
      (signal) {
        if (!mounted || signal.ephemeralId.isEmpty) return;
        setState(() {
          _signalsByToken[signal.ephemeralId] = signal;
        });
      },
      onError: (_) {
        // Ignore transient platform stream errors; status banner handles state.
      },
    );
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
          else
            ...signals.map((signal) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Card(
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
                ),
              );
            }),
        ],
      ),
    );
  }
}
