import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../auth/domain/auth_models.dart';
import 'domain/user_profile.dart';
import 'presentation/edit_profile_screen.dart';
import 'presentation/privacy_settings_screen.dart';
import 'presentation/public_profile_screen.dart';
import 'presentation/settings_screen.dart';

/// Tab 5: My Profile & Privacy entry.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.authRepository,
    required this.user,
    required this.profile,
    required this.onProfileChanged,
  });

  final AuthRepository authRepository;
  final AuthUser user;
  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileChanged;

  Future<void> _openEditProfile(BuildContext context) async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => EditProfileScreen(profile: profile),
      ),
    );
    if (updated != null) {
      onProfileChanged(updated);
    }
  }

  void _openPublicProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicProfileScreen(profile: profile),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          user: user,
          profile: profile,
          onProfileChanged: onProfileChanged,
          authRepository: authRepository,
        ),
      ),
    );
  }

  void _openPrivacySettings(BuildContext context) {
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

  @override
  Widget build(BuildContext context) {
    final initials = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()[0].toUpperCase()
        : 'N';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => _openSettings(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              NexoraColors.primary,
                              NexoraColors.secondary,
                            ],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.displayName,
                              style: const TextStyle(
                                color: NexoraColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (profile.headline.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                profile.headline,
                                style: const TextStyle(
                                  color: NexoraColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (profile.bio.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      profile.bio,
                      style: const TextStyle(
                        color: NexoraColors.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openEditProfile(context),
                          child: const Text('Edit Profile'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openPublicProfile(context),
                          child: const Text('Preview Public'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (profile.interests.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Interests',
              style: TextStyle(
                color: NexoraColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: profile.interests
                  .map(
                    (interest) => Chip(
                      label: Text(interest),
                      backgroundColor: NexoraColors.bgSurfaceElevated,
                      side: const BorderSide(color: NexoraColors.borderSubtle),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(
                profile.discoveryEnabled
                    ? Icons.radar_rounded
                    : Icons.shield_outlined,
                color: profile.discoveryEnabled
                    ? NexoraColors.success
                    : NexoraColors.textSecondary,
              ),
              title: const Text('Discovery Privacy'),
              subtitle: Text(
                profile.discoveryEnabled
                    ? 'Enabled · Rotating temporary IDs active'
                    : 'Off by default · Tap to manage',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openPrivacySettings(context),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.logout_rounded,
                color: NexoraColors.textSecondary,
              ),
              title: const Text('Sign Out'),
              onTap: authRepository.signOut,
            ),
          ),
        ],
      ),
    );
  }
}
