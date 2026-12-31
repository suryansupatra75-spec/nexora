import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../domain/auth_models.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Bold editorial poster-pill Welcome screen adapted for NEXORA.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.authRepository});

  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NexoraColors.bgCanvas,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A142C),
              NexoraColors.bgCanvas,
              Color(0xFF0B1024),
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 34)
                        .clamp(0.0, double.infinity)
                        .toDouble(),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: NexoraColors.bgSurfaceElevated,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: NexoraColors.borderSubtle,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 12,
                                    color: NexoraColors.accent,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'BLE · OFF BY DEFAULT',
                                    style: TextStyle(
                                      color: NexoraColors.textPrimary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                NexoraLogo(size: 22),
                                SizedBox(width: 6),
                                Text(
                                  'NEXORA.',
                                  style: TextStyle(
                                    color: NexoraColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Spacer(flex: 2),
                        const SizedBox(height: 18),
                        const Stack(
                          children: [
                            Positioned(
                              right: -12,
                              top: 6,
                              child: Opacity(
                                opacity: 0.14,
                                child: NexoraLogo(size: 196),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'NEARBY?',
                                  style: TextStyle(
                                    color: NexoraColors.textPrimary,
                                    fontSize: 54,
                                    fontWeight: FontWeight.w900,
                                    height: 0.90,
                                    letterSpacing: -2.0,
                                  ),
                                ),
                                Text(
                                  'MEET',
                                  style: TextStyle(
                                    color: NexoraColors.textPrimary,
                                    fontSize: 54,
                                    fontWeight: FontWeight.w900,
                                    height: 0.90,
                                    letterSpacing: -2.0,
                                  ),
                                ),
                                Text(
                                  'REAL.',
                                  style: TextStyle(
                                    color: NexoraColors.accent,
                                    fontSize: 54,
                                    fontWeight: FontWeight.w900,
                                    height: 0.90,
                                    letterSpacing: -2.0,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Spacer(flex: 2),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: NexoraColors.primary.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: NexoraColors.primary.withOpacity(0.32),
                            ),
                          ),
                          child: const Text(
                            'IN-ROOM RADAR · ROTATING IDS ·\n'
                            'OFFLINE BLUETOOTH & ONLINE SYNC',
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Row(
                          children: [
                            Expanded(
                              child: _PosterPillChip(
                                label: 'OPPORTUNITIES',
                                filled: true,
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: _PosterPillChip(
                                label: 'SKILL SWAP',
                                filled: false,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Material(
                          color: NexoraColors.primary,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SignupScreen(
                                    authRepository: authRepository,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              height: 58,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: const BoxDecoration(
                                      color: NexoraColors.bgCanvas,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.radar_rounded,
                                      color: NexoraColors.accent,
                                      size: 20,
                                    ),
                                  ),
                                  const Expanded(
                                    child: Text(
                                      'Get Started',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(
                                    width: 40,
                                    child: Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: const StadiumBorder(),
                            side: const BorderSide(
                              color: NexoraColors.borderSubtle,
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => LoginScreen(
                                  authRepository: authRepository,
                                ),
                              ),
                            );
                          },
                          child: const Text('I already have an account'),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Discovery is always OFF by default.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: NexoraColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PosterPillChip extends StatelessWidget {
  const _PosterPillChip({
    required this.label,
    required this.filled,
  });

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled
            ? NexoraColors.bgSurfaceElevated
            : NexoraColors.secondary.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: filled
              ? NexoraColors.borderSubtle
              : NexoraColors.secondary.withOpacity(0.45),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? NexoraColors.textPrimary : const Color(0xFFD8B4FE),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
