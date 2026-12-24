import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../domain/auth_models.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Editorial dark-mode Welcome screen with calm neutral hierarchy.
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
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: NexoraColors.bgSurfaceElevated,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: NexoraColors.borderSubtle,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const NexoraLogo(size: 28),
                          ),
                          const SizedBox(width: 14),
                          const Text(
                            'NEXORA',
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'Meet the right people in the same room.',
                        style: TextStyle(
                          color: NexoraColors.textPrimary,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Private, in-room networking with opt-in '
                        'Bluetooth discovery.',
                        style: TextStyle(
                          color: NexoraColors.textSecondary,
                          fontSize: 15,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Divider(),
                      const _FeatureRow(
                        icon: Icons.radar_rounded,
                        title: 'Discover nearby peers',
                        subtitle: 'Only visible when you switch it on.',
                      ),
                      const Divider(),
                      const _FeatureRow(
                        icon: Icons.layers_outlined,
                        title: 'Share what you need or offer',
                        subtitle: 'Collaborators, mentors, and projects.',
                      ),
                      const Divider(),
                      const _FeatureRow(
                        icon: Icons.swap_horiz_rounded,
                        title: 'Exchange skills directly',
                        subtitle: 'Trade what you know for what you learn.',
                      ),
                      const Divider(),
                      const Spacer(),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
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
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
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
                      const SizedBox(height: 16),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 13,
                            color: NexoraColors.textMuted,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Discovery is always OFF by default.',
                            style: TextStyle(
                              color: NexoraColors.textMuted,
                              fontSize: 12,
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon,
              color: NexoraColors.textSecondary,
              size: 20,
            ),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: NexoraColors.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
