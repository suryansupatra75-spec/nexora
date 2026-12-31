import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/theme/appearance.dart';
import '../../auth/domain/auth_models.dart';
import '../../network/domain/network_models.dart';
import '../domain/user_profile.dart';
import 'about_nexora_screen.dart';
import 'help_support_screen.dart';
import 'privacy_settings_screen.dart';
import 'profile_photo_view.dart';

/// Screen 18 — Settings & Account Management.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.user,
    required this.profile,
    required this.onProfileChanged,
    required this.authRepository,
    this.networkRepository,
    this.latestProfile,
  });

  final AuthUser user;
  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileChanged;
  final AuthRepository authRepository;
  final NetworkRepository? networkRepository;
  final UserProfile Function()? latestProfile;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late UserProfile _currentProfile;
  bool _deleting = false;
  bool _confirmingDelete = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _currentProfile = widget.latestProfile?.call() ?? widget.profile;
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) {
      _currentProfile = widget.latestProfile?.call() ?? widget.profile;
    }
  }

  void _handleProfileChanged(UserProfile next) {
    if (mounted) {
      setState(() => _currentProfile = next);
    } else {
      _currentProfile = next;
    }
    widget.onProfileChanged(next);
  }

  void _openPrivacy(BuildContext context) {
    final fresh = widget.latestProfile?.call() ?? _currentProfile;
    _currentProfile = fresh;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrivacySettingsScreen(
          profile: fresh,
          onProfileChanged: _handleProfileChanged,
          onDeleteAccount: widget.authRepository.deleteAccount,
          networkRepository: widget.networkRepository,
        ),
      ),
    );
  }

  Future<void> _showLegalInfo(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: context.palette.bgSurfaceElevated,
          title: const Text('Privacy Policy & Terms'),
          content: const Text(
            'NEXORA uses privacy-first local storage and rotating temporary '
            'Bluetooth IDs while discovery is switched on.\n\n'
            'Discovery is off by default, your email and phone number are '
            'never broadcast over Bluetooth, and deleting your account '
            'clears local data stored on this device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    if (_signingOut || _deleting) return;
    _signingOut = true;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: context.palette.bgSurfaceElevated,
            title: const Text('Sign out?'),
            content: const Text(
              'You can sign back in at any time. '
              'Discovery will stop while signed out.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Sign Out'),
              ),
            ],
          );
        },
      );
      if (confirmed == true) {
        await widget.authRepository.signOut();
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } finally {
      _signingOut = false;
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    if (_deleting || _confirmingDelete) return;
    _confirmingDelete = true;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: context.palette.bgSurfaceElevated,
            title: const Text('Delete account?'),
            content: const Text(
              'This removes your local profile, connections, messages, and '
              'opportunities stored on this device. This cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: context.palette.error,
                ),
                child: const Text('Delete'),
              ),
            ],
          );
        },
      );
    } finally {
      _confirmingDelete = false;
    }

    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await widget.authRepository.deleteAccount();
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (Appearance.of(context) != null) ...[
            const _GroupTitle('Appearance'),
            const AppearancePicker(),
            const SizedBox(height: 16),
          ],
          const _GroupTitle('Account'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: ProfileAvatar(
                    name: widget.user.displayName,
                    source: _currentProfile.avatarUrl,
                    size: 42,
                  ),
                  title: Text(
                    widget.user.displayName,
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(widget.user.email),
                ),
                const Divider(),
                ListTile(
                  enabled: !_deleting,
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Sign Out'),
                  onTap: () => _confirmSignOut(context),
                ),
                const Divider(),
                ListTile(
                  enabled: !_deleting,
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: context.palette.error,
                  ),
                  title: Text(
                    'Delete Account',
                    style: TextStyle(color: context.palette.error),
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
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded),
                  title: const Text('Help & Support'),
                  subtitle: const Text('FAQs, discovery & privacy guide'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HelpSupportScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About NEXORA'),
                  subtitle: const Text('Version 1.0.0 · Privacy-first'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutNexoraScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.policy_outlined),
                  title: const Text('Privacy Policy & Terms'),
                  subtitle: const Text('Tap to view local privacy summary'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showLegalInfo(context),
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
        style: TextStyle(
          color: context.palette.textPrimary,
          fontFamily: 'NexoraEditorial',
          fontSize: 23,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
