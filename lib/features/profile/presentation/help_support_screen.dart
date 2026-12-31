import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';

/// Stitch #63 — Help & Support FAQ screen.
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  static const List<({String question, String answer})> _faqs = [
    (
      question: 'How does Bluetooth discovery protect my privacy?',
      answer: 'Discovery is always OFF by default. When you switch it on, '
          'NEXORA only shares opt-in proximity signals using short-lived '
          'tokens. Your email address and phone number are never broadcast '
          'over Bluetooth.',
    ),
    (
      question: 'What are rotating temporary IDs?',
      answer: 'Instead of broadcasting a permanent identifier, your device '
          'periodically rotates a random ephemeral ID. This reduces the risk of persistent device tracking across discovery sessions.',
    ),
    (
      question: 'How do connecting and messaging work offline vs online?',
      answer: 'When two people are actively discovering nearby, requests and '
          'short updates can be exchanged directly over Bluetooth Low Energy. '
          'If a peer is out of range, actions are saved locally until they '
          'are reachable again or backend sync is enabled.',
    ),
    (
      question: 'How are profile photos and Supabase sync handled?',
      answer: 'Profile details and selected photos are stored locally on '
          'your device first so the app stays responsive. When Supabase is '
          'configured, verified profile updates and ephemeral tokens can sync '
          'securely with the backend.',
    ),
    (
      question: 'How do blocking and reporting work?',
      answer: 'Open any member profile or tap the more options menu in '
          'Network to block or report someone. Blocked members are hidden '
          'from nearby discovery, requests, and your skill matches.',
    ),
    (
      question: 'How do I delete my account and data?',
      answer: 'Go to Settings and tap Delete Account. Confirming removes '
          'your local profile, connections, messages, and opportunities '
          'stored on this device. This action cannot be undone.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Frequently Asked Questions',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontFamily: 'NexoraEditorial',
                fontSize: 27,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      iconColor: context.palette.textSecondary,
                      collapsedIconColor: context.palette.textMuted,
                      title: Text(
                        _faqs[i].question,
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _faqs[i].answer,
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.palette.accent.withOpacity(.25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.palette.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.privacy_tip_outlined,
                    size: 18,
                    color: context.palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Discovery stays off until you enable it. Check Privacy & '
                    'Discovery Settings anytime to review visibility.',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
