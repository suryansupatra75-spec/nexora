import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/auth_models.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Bold yellow & black editorial poster Welcome screen with layered characters.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.authRepository});

  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final heroHeight = (size.height * 0.56).clamp(360.0, 520.0).toDouble();

    return Scaffold(
      backgroundColor: NexoraColors.bgCanvas,
      body: SafeArea(
        child: SingleChildScrollView(
          child: SizedBox(
            height: (size.height - MediaQuery.paddingOf(context).vertical)
                .clamp(680.0, double.infinity)
                .toDouble(),
            child: Stack(
              children: [
                // Subtle outlined background poster watermark behind controls.
                const Positioned(
                  left: -10,
                  right: -10,
                  bottom: 16,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.09,
                      child: Column(
                        children: [
                          Text(
                            'NEARBY?',
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 82,
                              fontWeight: FontWeight.w900,
                              height: 0.86,
                              letterSpacing: -3,
                            ),
                          ),
                          Text(
                            'NEXORA',
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 82,
                              fontWeight: FontWeight.w900,
                              height: 0.86,
                              letterSpacing: -3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Main poster composition.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top bar: location/BLE pill + bold NEXORA. wordmark.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 18, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: NexoraColors.bgSurfaceElevated,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: NexoraColors.borderSubtle,
                              ),
                            ),
                            child: const Text(
                              'NEARBY · BLE OFF ▾',
                              style: TextStyle(
                                color: NexoraColors.textPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const Text(
                            'NEXORA.',
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Layered headline + streetwear anime character cutout.
                    SizedBox(
                      height: heroHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Positioned(
                            left: 16,
                            right: 16,
                            top: 8,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'NEARBY?',
                                  style: TextStyle(
                                    color: NexoraColors.textPrimary,
                                    fontSize: 66,
                                    fontWeight: FontWeight.w900,
                                    height: 0.88,
                                    letterSpacing: -2.8,
                                  ),
                                ),
                                Text(
                                  'MEET',
                                  style: TextStyle(
                                    color: NexoraColors.textPrimary,
                                    fontSize: 68,
                                    fontWeight: FontWeight.w900,
                                    height: 0.88,
                                    letterSpacing: -2.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Giant bottom word peeking behind characters.
                          const Positioned(
                            left: 16,
                            right: 16,
                            bottom: 0,
                            child: Text(
                              'REAL.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFFFFE54C),
                                fontSize: 82,
                                fontWeight: FontWeight.w900,
                                height: 0.85,
                                letterSpacing: -3.2,
                              ),
                            ),
                          ),
                          // Custom editorial character illustration cutout.
                          Positioned.fill(
                            top: 44,
                            child: Image.asset(
                              'assets/images/nexora_creators.png',
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomCenter,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Bottom translucent yellow info pill card.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: NexoraColors.bgSurface.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.45),
                          ),
                        ),
                        child: const Text(
                          'IN-ROOM RADAR · ROTATING IDS ·\n'
                          'OFFLINE BLE · ONLINE SYNC',
                          style: TextStyle(
                            color: NexoraColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Dual split pill buttons.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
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
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: NexoraColors.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'JOIN NOW',
                                  style: TextStyle(
                                    color: NexoraColors.bgCanvas,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => LoginScreen(
                                      authRepository: authRepository,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: NexoraColors.bgSurfaceElevated,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.55),
                                  ),
                                ),
                                child: const Text(
                                  'LOG IN',
                                  style: TextStyle(
                                    color: NexoraColors.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Signature dark oversized action pill CTA.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Material(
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
                            padding: const EdgeInsets.symmetric(horizontal: 10),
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
                                    color: NexoraColors.primary,
                                    size: 20,
                                  ),
                                ),
                                const Expanded(
                                  child: Text(
                                    'Get Started',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: NexoraColors.bgCanvas,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(
                                  width: 40,
                                  child: Icon(
                                    Icons.arrow_forward_rounded,
                                    color: NexoraColors.bgCanvas,
                                    size: 22,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Discovery is always OFF by default.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: NexoraColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
