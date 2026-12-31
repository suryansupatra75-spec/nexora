import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';

/// Stitch #66 — About NEXORA screen.
class AboutNexoraScreen extends StatelessWidget {
  const AboutNexoraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About NEXORA')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: NexoraColors.accent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: NexoraColors.borderSubtle),
              ),
              alignment: Alignment.center,
              child: const NexoraLogo(size: 56),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'NEXORA',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: NexoraColors.textPrimary,
              fontFamily: 'NexoraPoster',
              fontSize: 62,
              fontWeight: FontWeight.w700,
              height: 1,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Version 1.0.0',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: NexoraColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Private, in-room networking designed to help people meet '
            'collaborators, mentors, and peers in the same physical space '
            'without sacrificing control over their personal data.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: NexoraColors.textSecondary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Privacy-First Principles',
              style: TextStyle(
                color: NexoraColors.textPrimary,
                fontFamily: 'NexoraEditorial',
                fontSize: 23,
                fontWeight: FontWeight.w700,
                letterSpacing: -.3,
              ),
            ),
          ),
          const Card(
            child: Column(
              children: [
                _PrincipleTile(
                  icon: Icons.bluetooth_searching_rounded,
                  title: 'Opt-in discovery',
                  subtitle: 'Bluetooth discovery is always off by default.',
                ),
                Divider(height: 1, indent: 56),
                _PrincipleTile(
                  icon: Icons.autorenew_rounded,
                  title: 'Rotating temporary IDs',
                  subtitle:
                      'Broadcast tokens rotate to reduce persistent tracking.',
                ),
                Divider(height: 1, indent: 56),
                _PrincipleTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'No private contact leaks',
                  subtitle: 'Email and phone are never shared over BLE.',
                ),
                Divider(height: 1, indent: 56),
                _PrincipleTile(
                  icon: Icons.shield_outlined,
                  title: 'You stay in control',
                  subtitle: 'Pause, stop, block, or delete data anytime.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Made for real-world networking',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: NexoraColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrincipleTile extends StatelessWidget {
  const _PrincipleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(icon, size: 20, color: NexoraColors.textSecondary),
      title: Text(
        title,
        style: const TextStyle(
          color: NexoraColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: NexoraColors.textSecondary,
          fontSize: 12,
          height: 1.35,
        ),
      ),
    );
  }
}
