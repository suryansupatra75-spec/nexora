import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../network/domain/network_models.dart';
import '../domain/user_profile.dart';
import 'blocked_users_screen.dart';

/// Screen 17 — Privacy & Discovery Settings (granular visibility controls).
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({
    super.key,
    required this.profile,
    required this.onProfileChanged,
    required this.onDeleteAccount,
    this.networkRepository,
  });

  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileChanged;
  final Future<void> Function() onDeleteAccount;
  final NetworkRepository? networkRepository;

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  static const List<int> _autoPauseOptions = [1, 2, 4, 8];

  late UserProfile _profile;
  StreamSubscription<void>? _networkSub;
  bool _deleting = false;
  bool _confirmingDelete = false;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _subscribeNetwork();
  }

  void _subscribeNetwork() {
    _networkSub?.cancel();
    _networkSub = widget.networkRepository?.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant PrivacySettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) {
      _profile = widget.profile;
    }
    if (oldWidget.networkRepository != widget.networkRepository) {
      _subscribeNetwork();
    }
  }

  @override
  void dispose() {
    _networkSub?.cancel();
    super.dispose();
  }

  void _update(UserProfile next) {
    setState(() => _profile = next);
    widget.onProfileChanged(next);
  }

  Future<void> _confirmDeleteAccount() async {
    if (_deleting || _confirmingDelete) return;
    _confirmingDelete = true;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: NexoraColors.bgSurfaceElevated,
            title: const Text('Delete account?'),
            content: const Text(
              'This removes your local profile, connections, messages, and '
              'opportunities on this device. This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: NexoraColors.error,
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
      await widget.onDeleteAccount();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedPause = _autoPauseOptions.contains(_profile.autoPauseHours)
        ? _profile.autoPauseHours
        : 1;
    final blockedIds = widget.networkRepository?.blockedUserIds ?? const {};

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Your visibility',
            style: TextStyle(
              color: NexoraColors.textPrimary,
              fontFamily: 'NexoraEditorial',
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Choose when nearby members can discover you and which profile details you share.',
            style: TextStyle(
              color: NexoraColors.textSecondary,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Card(
            color: NexoraColors.bgSurface,
            child: Column(
              children: [
                SwitchListTile(
                  value: _profile.discoveryEnabled,
                  onChanged: (value) {
                    _update(_profile.copyWith(discoveryEnabled: value));
                  },
                  title: const Text('Living Network Discovery'),
                  subtitle: const Text(
                    'Off by default. Allow nearby NEXORA members to detect '
                    'your temporary ID over BLE.',
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: _profile.showApproxPresence,
                  onChanged: (value) {
                    _update(_profile.copyWith(showApproxPresence: value));
                  },
                  title: const Text('Show approximate presence'),
                  subtitle: const Text(
                    'Never shows exact meter distance or personal contact '
                    'details.',
                  ),
                ),
                const Divider(),
                ListTile(
                  title: const Text('Auto-pause discovery'),
                  subtitle: const Text(
                    'Automatically pause Bluetooth discovery after timer.',
                  ),
                  trailing: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selectedPause,
                      dropdownColor: NexoraColors.bgSurfaceElevated,
                      items: _autoPauseOptions
                          .map(
                            (hours) => DropdownMenuItem<int>(
                              value: hours,
                              child: Text('${hours}h'),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (hours) {
                        if (hours != null) {
                          _update(_profile.copyWith(autoPauseHours: hours));
                        }
                      },
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  title: const Text('Rotate temporary BLE IDs'),
                  subtitle: const Text(
                    'Enforced for privacy. Personal data is never broadcast.',
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: NexoraColors.success.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Locked ON',
                      style: TextStyle(
                        color: NexoraColors.success,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Profile Visibility',
            style: TextStyle(
              color: NexoraColors.textPrimary,
              fontFamily: 'NexoraEditorial',
              fontSize: 23,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: _profile.isPublic,
                  onChanged: (v) => _update(_profile.copyWith(isPublic: v)),
                  title: const Text('Public profile visibility'),
                ),
                const Divider(),
                SwitchListTile(
                  value: _profile.showBio,
                  onChanged: (v) => _update(_profile.copyWith(showBio: v)),
                  title: const Text('Show bio'),
                ),
                const Divider(),
                SwitchListTile(
                  value: _profile.showExperience,
                  onChanged: (v) =>
                      _update(_profile.copyWith(showExperience: v)),
                  title: const Text('Show experience & education'),
                ),
                const Divider(),
                SwitchListTile(
                  value: _profile.showProjects,
                  onChanged: (v) => _update(_profile.copyWith(showProjects: v)),
                  title: const Text('Show projects'),
                ),
                const Divider(),
                SwitchListTile(
                  value: _profile.showSocialLinks,
                  onChanged: (v) =>
                      _update(_profile.copyWith(showSocialLinks: v)),
                  title: const Text('Show social links'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.block_rounded,
                color: NexoraColors.textSecondary,
              ),
              title: const Text('Blocked Users'),
              subtitle: Text(
                blockedIds.isEmpty
                    ? 'Manage blocked accounts'
                    : '${blockedIds.length} account(s) blocked',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BlockedUsersScreen(
                      initialBlockedIds:
                          widget.networkRepository?.blockedUserIds ?? const {},
                      blockedNames:
                          widget.networkRepository?.blockedMemberNames ??
                              const {},
                      onUnblock: widget.networkRepository?.unblockUser,
                    ),
                  ),
                );
                if (mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(height: 20),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: NexoraColors.error.withOpacity(0.45)),
            ),
            child: ListTile(
              enabled: !_deleting,
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: NexoraColors.error,
              ),
              title: const Text(
                'Delete Account',
                style: TextStyle(
                  color: NexoraColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Permanently remove your account and all associated data.',
              ),
              onTap: _confirmDeleteAccount,
            ),
          ),
        ],
      ),
    );
  }
}
