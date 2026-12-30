import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';

/// Three-step swipeable onboarding matching the Stitch Onboarding 01–03 flow.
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

  static const _steps = <_OnboardingStep>[
    _OnboardingStep(
      icon: Icons.radar_rounded,
      accent: NexoraColors.primary,
      title: 'Discover People',
      subtitle:
          'Opt-in BLE proximity radar surfaces relevant people nearby '
          'using rotating temporary IDs—privacy first.',
      highlights: [
        _StepHighlight(
          icon: Icons.bluetooth_searching_rounded,
          label: 'Discovery stays off until you enable it',
        ),
        _StepHighlight(
          icon: Icons.shield_outlined,
          label: 'Rotating temp IDs protect your identity',
        ),
      ],
    ),
    _OnboardingStep(
      icon: Icons.explore_outlined,
      accent: NexoraColors.accent,
      title: 'Discover Opportunities',
      subtitle:
          'Post concise I NEED and I OFFER cards to find collaborators, '
          'mentors, and projects right around you.',
      highlights: [
        _StepHighlight(
          icon: Icons.handshake_outlined,
          label: 'Clear I NEED and I OFFER intent tags',
        ),
        _StepHighlight(
          icon: Icons.layers_outlined,
          label: 'Built for founders, builders, and mentors',
        ),
      ],
    ),
    _OnboardingStep(
      icon: Icons.swap_horiz_rounded,
      accent: NexoraColors.secondary,
      title: 'Exchange Skills',
      subtitle:
          'Share what you can teach and what you want to learn so '
          'smart matches surface complementary peers.',
      highlights: [
        _StepHighlight(
          icon: Icons.school_outlined,
          label: 'Teach what you know in focused sessions',
        ),
        _StepHighlight(
          icon: Icons.auto_awesome_outlined,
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
      backgroundColor: NexoraColors.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: widget.onComplete,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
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
    required this.title,
    required this.subtitle,
    required this.highlights,
  });

  final IconData icon;
  final Color accent;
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
        children: [
          const SizedBox(height: 24),
          _EngineeredIconFrame(icon: step.icon, accent: step.accent),
          const SizedBox(height: 36),
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: NexoraColors.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              step.subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: NexoraColors.textSecondary,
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
              color: NexoraColors.bgSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: NexoraColors.borderSubtle),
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
                          color: step.accent.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          step.highlights[i].label,
                          style: const TextStyle(
                            color: NexoraColors.textPrimary,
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

class _EngineeredIconFrame extends StatelessWidget {
  const _EngineeredIconFrame({required this.icon, required this.accent});

  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 148,
            height: 148,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: NexoraColors.borderSubtle),
            ),
          ),
          Container(
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              color: NexoraColors.bgSurface,
              shape: BoxShape.circle,
              border: Border.all(color: accent.withOpacity(0.28)),
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: NexoraColors.bgSurfaceElevated,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withOpacity(0.45)),
            ),
            child: Icon(icon, size: 28, color: accent),
          ),
        ],
      ),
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
            color: isActive ? NexoraColors.primary : NexoraColors.borderSubtle,
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}
