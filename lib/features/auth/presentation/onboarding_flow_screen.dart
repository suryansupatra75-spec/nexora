import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import 'editorial_hero.dart';

/// Button-driven tour. Horizontal drags must not advance a step.
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({
    super.key,
    required this.onComplete,
  });

  final VoidCallback onComplete;

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  List<_OnboardingStep> get _steps => <_OnboardingStep>[
        _OnboardingStep(
          icon: Icons.radar_rounded,
          accent: context.palette.primary,
          asset: 'assets/images/nexora_editorial_hero.jpg',
          title: 'Discover People',
          subtitle:
              'Opt-in BLE proximity radar surfaces relevant people nearby '
              'using rotating temporary IDs—privacy first.',
          highlights: [
            const _StepHighlight(
              icon: Icons.bluetooth_searching_rounded,
              label: 'Discovery stays off until you enable it',
            ),
            const _StepHighlight(
              icon: Icons.shield_outlined,
              label: 'Rotating IDs reduce persistent device tracking',
            ),
          ],
        ),
        _OnboardingStep(
          icon: Icons.explore_outlined,
          accent: context.palette.accent,
          asset: 'assets/images/nexora_editorial_exchange.jpg',
          title: 'Discover Opportunities',
          subtitle:
              'Post concise I NEED and I OFFER cards to find collaborators, '
              'mentors, and projects right around you.',
          highlights: [
            const _StepHighlight(
              icon: Icons.handshake_outlined,
              label: 'Clear I NEED and I OFFER intent tags',
            ),
            const _StepHighlight(
              icon: Icons.layers_outlined,
              label: 'Built for founders, builders, and mentors',
            ),
          ],
        ),
        _OnboardingStep(
          icon: Icons.swap_horiz_rounded,
          accent: context.palette.secondary,
          asset: 'assets/images/nexora_editorial_skills.jpg',
          title: 'Exchange Skills',
          subtitle: 'Share what you can teach and what you want to learn so '
              'matching can surface complementary peers.',
          highlights: [
            const _StepHighlight(
              icon: Icons.school_outlined,
              label: 'Teach what you know in focused sessions',
            ),
            const _StepHighlight(
              icon: Icons.compare_arrows_rounded,
              label: 'Surface reciprocal skill exchange matches',
            ),
          ],
        ),
      ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _handleNext() {
    if (_currentIndex < _steps.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentIndex == _steps.length - 1;
    return Scaffold(
      backgroundColor: context.palette.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const NexoraLogo(size: 26),
                  const SizedBox(width: 8),
                  Text(
                    'NEXORA.',
                    style: TextStyle(
                      fontFamily: 'NexoraPoster',
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 24,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onComplete,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                physics: const NeverScrollableScrollPhysics(),
                controller: _pageController,
                itemCount: _steps.length,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                },
                itemBuilder: (context, index) {
                  return _OnboardingPage(step: _steps[index]);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PageIndicator(
                    count: _steps.length,
                    currentIndex: _currentIndex,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _handleNext,
                      child: Text(isLast ? 'Get Started' : 'Next'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingStep {
  const _OnboardingStep({
    required this.icon,
    required this.accent,
    required this.asset,
    required this.title,
    required this.subtitle,
    required this.highlights,
  });

  final IconData icon;
  final Color accent;
  final String asset;
  final String title;
  final String subtitle;
  final List<_StepHighlight> highlights;
}

class _StepHighlight {
  const _StepHighlight({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.step});

  final _OnboardingStep step;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          EditorialHero(
            height: 200,
            asset: step.asset,
          ),
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: _StepIcon(icon: step.icon, accent: step.accent),
          ),
          const SizedBox(height: 10),
          Text(
            step.title,
            style: TextStyle(
              color: context.palette.textPrimary,
              fontFamily: 'NexoraEditorial',
              fontSize: 36,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              step.subtitle,
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.05,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 28),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.palette.bgSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.palette.textPrimary, width: 1),
            ),
            child: Column(
              children: [
                for (var i = 0; i < step.highlights.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          step.highlights[i].icon,
                          size: 18,
                          color: context.palette.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          step.highlights[i].label,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({required this.icon, required this.accent});

  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: accent == context.palette.primary
            ? context.palette.primarySoft
            : accent.withOpacity(.25),
        border: Border.all(color: context.palette.textPrimary),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 24, color: context.palette.textPrimary),
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.count, required this.currentIndex});

  final int count;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (index) {
        final isActive = index == currentIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 22 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive
                ? context.palette.primary
                : context.palette.borderSubtle,
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}
