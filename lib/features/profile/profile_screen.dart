import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';

/// Tab 5: Profile & Privacy Settings shell.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          NexoraStateCard(
            icon: Icons.person_outline_rounded,
            title: 'Profile & Privacy',
            message:
                'Supabase Auth, profile editing, skills management, privacy settings, and account deletion arrive in Phase 2.',
            accentColor: NexoraColors.secondary,
          ),
        ],
      ),
    );
  }
}
