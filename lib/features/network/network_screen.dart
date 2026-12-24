import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';

/// Tab 3: Network — Requests & Accepted Connections shell.
class NetworkScreen extends StatelessWidget {
  const NetworkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Network')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          NexoraStateCard(
            icon: Icons.hub_rounded,
            title: 'Connections & Requests',
            message:
                'Connection requests, accepted connections, blocking, and reporting connect to Supabase in Phase 4.',
            accentColor: NexoraColors.primary,
          ),
        ],
      ),
    );
  }
}
