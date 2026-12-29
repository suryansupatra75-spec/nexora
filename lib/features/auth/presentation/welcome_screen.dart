import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../domain/auth_models.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Sleek, calm dark-mode Welcome screen with light visual proportions.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.authRepository});

  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 40)
                      .clamp(0.0, double.infinity)
                      .toDouble(),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: NexoraColors.bgSurfaceElevated,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: NexoraColors.borderSubtle,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const NexoraLogo(size: 22),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'NEXORA',
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.8,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(flex: 2),
                      const Text(
                        'Meet the right people in the same room.',
                        style: TextStyle(
                          color: NexoraColors.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          height: 1.18,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Private, in-room networking with opt-in '
                        'Bluetooth discovery.',
                        style: TextStyle(
                          color: NexoraColors.textSecondary,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 28),
                      const _FeatureRow(
                        icon: Icons.radar_rounded,
                        title: 'Discover nearby peers',
                        subtitle: 'Only visible when you switch it on.',
                      ),
                      const Divider(height: 20),
                      const _FeatureRow(
                        icon: Icons.layers_outlined,
                        title: 'Share needs and offers',
                        subtitle: 'Find collaborators, mentors, and projects.',
                      ),
                      const Divider(height: 20),
                      const _FeatureRow(
                        icon: Icons.swap_horiz_rounded,
                        title: 'Exchange skills directly',
                        subtitle: 'Trade what you know for what you learn.',
                      ),
                      const Spacer(flex: 3),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SignupScreen(authRepository: authRepository),
                            ),
                          );
                        },
                        child: const Text('Get Started'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  LoginScreen(authRepository: authRepository),
                            ),
                          );
                        },
                        child: const Text('I already have an account'),
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 12,
                            color: NexoraColors.textMuted,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Discovery is always OFF by default.',
                            style: TextStyle(
                              color: NexoraColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, color: NexoraColors.textSecondary, size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: NexoraColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: NexoraColors.textSecondary,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
