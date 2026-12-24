import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';

/// Tab 4: Messages — Private Realtime conversations shell.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          NexoraStateCard(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Private Messaging',
            message:
                '1:1 Realtime chat threads and FCM notifications connect in Phase 4 after connections are authorized via RLS.',
            accentColor: NexoraColors.accent,
          ),
        ],
      ),
    );
  }
}
