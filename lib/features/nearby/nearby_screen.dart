import 'package:flutter/material.dart';

import '../../core/ble/ble_models.dart';
import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/nexora_logo.dart';
import '../../core/widgets/state_cards.dart';

/// Tab 1: Living Network (Nearby Radar shell).
/// Discovery starts OFF by default per Rule 8.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key, required this.bleService});

  final BleService bleService;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  DiscoveryState _state = DiscoveryState.idle;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStatus();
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
              // Placeholder rotating token for Phase 1 stub; Phase 3 uses Edge Function.
              ephemeralId: 'stub-${DateTime.now().millisecondsSinceEpoch}',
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
      if (mounted) setState(() => _state = next);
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
      _ => NexoraColors.textMuted,
    };
    final statusLabel = switch (_state) {
      DiscoveryState.active => 'Discovery Active · BLE Nearby',
      DiscoveryState.paused => 'Discovery Paused',
      DiscoveryState.unsupported => 'BLE Unavailable',
      DiscoveryState.idle => 'Discovery Off (Default)',
    };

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
                      if (_state != DiscoveryState.idle) ...[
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
          const Text(
            'Nearby People',
            style: TextStyle(
              color: NexoraColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          const NexoraStateCard(
            icon: Icons.bluetooth_searching_rounded,
            title: 'No people nearby yet',
            message:
                'Live BLE scanning and backend ephemeral ID verification arrive in Phase 3. Discovery stays OFF by default until you opt in.',
          ),
        ],
      ),
    );
  }
}
