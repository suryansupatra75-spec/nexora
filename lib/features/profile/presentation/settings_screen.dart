import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../auth/domain/auth_models.dart';
import '../domain/user_profile.dart';
import 'privacy_settings_screen.dart';

/// Screen 18 — Settings & Account Management.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.user,
    required this.profile,
    required this.onProfileChanged,
    required this.authRepository,
  });

  final AuthUser user;
  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileChanged;
  final AuthRepository authRepository;

  void _openPrivacy(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrivacySettingsScreen(
          profile: profile,
          onProfileChanged: onProfileChanged,
          onDeleteAccount: authRepository.deleteAccount,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: NexoraColors.bgSurfaceElevated,
          title: const Text('Delete account?'),
          content: const Text(
            'This permanently deletes your profile, connections, messages, and opportunities via secure backend deletion.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: NexoraColors.error),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await authRepository.deleteAccount();
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _GroupTitle('Account'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(user.displayName),
                  subtitle: Text(user.email),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Sign Out'),
                  onTap: () async {
                    await authRepository.signOut();
                    if (context.mounted) {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: NexoraColors.error,
                  ),
                  title: const Text(
                    'Delete Account',
                    style: TextStyle(color: NexoraColors.error),
                  ),
                  onTap: () => _confirmDelete(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _GroupTitle('Privacy & Safety'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Privacy & Discovery Settings'),
              subtitle: const Text(
                'Control BLE discovery and section visibility.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openPrivacy(context),
            ),
          ),
          const SizedBox(height: 18),
          const _GroupTitle('Support & Legal'),
          const Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('About NEXORA'),
                  subtitle: Text('Version 0.1.0 · Privacy-first networking'),
                ),
                Divider(),
                ListTile(
                  leading: Icon(Icons.policy_outlined),
                  title: Text('Privacy Policy & Terms'),
                  subtitle: Text('HTTPS legal links configured before launch'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: NexoraColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
