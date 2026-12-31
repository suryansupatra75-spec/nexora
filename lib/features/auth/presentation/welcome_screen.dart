import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../domain/auth_models.dart';
import 'editorial_hero.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Editorial welcome page with a real-world illustration and opt-in discovery.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.authRepository});

  final AuthRepository authRepository;

  void _join(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SignupScreen(authRepository: authRepository),
      ),
    );
  }

  void _login(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(authRepository: authRepository),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final heroHeight = (MediaQuery.sizeOf(context).height * .31)
        .clamp(175.0, 280.0)
        .toDouble();
    return Scaffold(
      backgroundColor: context.palette.bgCanvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const NexoraLogo(size: 32),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'NEXORA.',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontFamily: 'NexoraPoster',
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.4,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.bgSurface,
                          borderRadius: BorderRadius.circular(24),
                          border:
                              Border.all(color: context.palette.borderSubtle),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bluetooth_disabled_rounded,
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Discovery off',
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'NEARBY?',
                    style: TextStyle(
                      color: context.palette.primary,
                      fontFamily: 'NexoraHand',
                      fontSize: 26,
                      height: 1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Text(
                          'MEET',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontFamily: 'NexoraPoster',
                            fontSize: 86,
                            height: .92,
                            letterSpacing: -1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Text(
                          'REAL.',
                          style: TextStyle(
                            color: context.palette.primary,
                            fontFamily: 'NexoraPoster',
                            fontSize: 86,
                            height: .92,
                            letterSpacing: -1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Meet people, share skills and find opportunities in the places you already go.',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  EditorialHero(height: heroHeight),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.palette.primary,
                        foregroundColor: context.palette.bgSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: () => _join(context),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: context.palette.accent,
                            ),
                            child: Icon(
                              Icons.radar_rounded,
                              color: context.palette.textPrimary,
                              size: 19,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'Get Started',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_forward_rounded, size: 22),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => _login(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: BorderSide(color: context.palette.textPrimary),
                    ),
                    child: const Text('LOG IN'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        color: context.palette.textSecondary,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Discovery is always OFF by default.',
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
