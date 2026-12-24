import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../domain/user_profile.dart';

/// Screen 09 — Profile Photo & Cover Image Manager.
/// Uses validated storage URLs only; never stores raw image bytes in DB.
class ProfileMediaScreen extends StatefulWidget {
  const ProfileMediaScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ProfileMediaScreen> createState() => _ProfileMediaScreenState();
}

class _ProfileMediaScreenState extends State<ProfileMediaScreen> {
  final _avatarUrlCtrl = TextEditingController();
  final _coverUrlCtrl = TextEditingController();
  late UserProfile _profile;
  String? _error;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _avatarUrlCtrl.text = _profile.avatarUrl ?? '';
    _coverUrlCtrl.text = _profile.coverUrl ?? '';
  }

  @override
  void dispose() {
    _avatarUrlCtrl.dispose();
    _coverUrlCtrl.dispose();
    super.dispose();
  }

  void _applyAvatarUrl() {
    final raw = _avatarUrlCtrl.text.trim();
    final err = InputValidators.httpsUrl(raw, required: true);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _error = null;
      _profile = _profile.copyWith(avatarUrl: raw);
    });
  }

  void _applyCoverUrl() {
    final raw = _coverUrlCtrl.text.trim();
    final err = InputValidators.httpsUrl(raw, required: true);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _error = null;
      _profile = _profile.copyWith(coverUrl: raw);
    });
  }

  void _save() {
    Navigator.of(context).pop(_profile);
  }

  @override
  Widget build(BuildContext context) {
    final initial = _profile.displayName.trim().isNotEmpty
        ? _profile.displayName.trim()[0].toUpperCase()
        : 'N';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Photos & Cover'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Done')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cover Image',
                    style: TextStyle(
                      color: NexoraColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: NexoraColors.bgSurfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      image: _profile.coverUrl != null
                          ? DecorationImage(
                              image: NetworkImage(_profile.coverUrl!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: _profile.coverUrl == null
                        ? const Text(
                            'No cover image',
                            style: TextStyle(color: NexoraColors.textMuted),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _coverUrlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Cover Image URL (https://)',
                      hintText: 'https://your-storage/cover.jpg',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _applyCoverUrl,
                          child: const Text('Update Cover'),
                        ),
                      ),
                      if (_profile.coverUrl != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _coverUrlCtrl.clear();
                            setState(() {
                              _profile = _profile.copyWith(clearCoverUrl: true);
                            });
                          },
                          child: const Text('Remove'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Profile Photo',
                    style: TextStyle(
                      color: NexoraColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: CircleAvatar(
                      radius: 44,
                      backgroundColor: NexoraColors.primary.withOpacity(0.2),
                      backgroundImage: _profile.avatarUrl != null
                          ? NetworkImage(_profile.avatarUrl!)
                          : null,
                      child: _profile.avatarUrl == null
                          ? Text(
                              initial,
                              style: const TextStyle(
                                color: NexoraColors.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _avatarUrlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Profile Photo URL (https://)',
                      hintText: 'https://your-storage/avatar.jpg',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _applyAvatarUrl,
                          child: const Text('Update Photo'),
                        ),
                      ),
                      if (_profile.avatarUrl != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _avatarUrlCtrl.clear();
                            setState(() {
                              _profile =
                                  _profile.copyWith(clearAvatarUrl: true);
                            });
                          },
                          child: const Text('Remove'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: NexoraColors.error, fontSize: 13),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Supported formats: JPG, PNG, WebP (max 5 MB). '
            'Direct uploads connect to Supabase Storage bucket profile-media.',
            style: TextStyle(color: NexoraColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
