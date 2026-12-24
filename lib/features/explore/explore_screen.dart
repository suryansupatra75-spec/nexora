import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';

/// Tab 2: Explore — Opportunity Radar & Skill Exchange shell.
class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Explore')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          NexoraStateCard(
            icon: Icons.explore_rounded,
            title: 'Opportunity Radar',
            message:
                'I NEED / I OFFER opportunities, search filters, and Skill Exchange matching connect to Supabase in Phase 5.',
            accentColor: NexoraColors.secondary,
          ),
        ],
      ),
    );
  }
}
