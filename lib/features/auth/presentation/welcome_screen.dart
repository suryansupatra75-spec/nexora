import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../domain/auth_models.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Welcome onboarding screen matching Stitch (`NEXORA - Welcome`).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.authRepository});

  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 136,
                height: 136,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: NexoraColors.primary.withOpacity(0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: NexoraColors.secondary.withOpacity(0.32),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const NexoraLogo(size: 46),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'NEXORA',
                style: TextStyle(
                  color: NexoraColors.textPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Meet the right people in the same room.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: NexoraColors.textSecondary,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 36),
              const _ValueRow(
                icon: Icons.bluetooth_searching_rounded,
                color: NexoraColors.primary,
                text: 'Nearby Discovery (Opt-in BLE)',
              ),
              const SizedBox(height: 14),
              const _ValueRow(
                icon: Icons.layers_outlined,
                color: NexoraColors.secondary,
                text: 'I NEED / I OFFER Opportunities',
              ),
              const SizedBox(height: 14),
              const _ValueRow(
                icon: Icons.swap_horiz_rounded,
                color: NexoraColors.accent,
                text: 'Skill Exchange Matching',
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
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
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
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
              ),
              const SizedBox(height: 16),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 14,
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
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: NexoraColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
