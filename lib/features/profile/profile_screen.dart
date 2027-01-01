import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/media/media_picker_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../auth/domain/auth_models.dart';
import '../network/domain/network_models.dart';
import '../nearby/discovery_card.dart';
import 'domain/user_profile.dart';
import 'domain/profile_sections.dart';
import 'presentation/edit_profile_screen.dart';
import 'presentation/experience_education_screen.dart';
import 'presentation/project_showcase_screen.dart';
import 'presentation/skills_interests_screen.dart';
import 'presentation/social_links_screen.dart';
import 'presentation/photo_gallery_lightbox.dart';
import 'presentation/privacy_settings_screen.dart';
import 'presentation/profile_media_screen.dart';
import 'presentation/profile_photo_view.dart';
import 'presentation/profile_posts.dart';
import 'presentation/profile_identity.dart';
import 'presentation/public_profile_screen.dart';
import 'presentation/settings_screen.dart';

/// Tab 5: My Profile & Privacy entry.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.authRepository,
    required this.user,
    required this.profile,
    required this.onProfileChanged,
    this.mediaPickerService,
    this.networkRepository,
    this.latestProfile,
    this.card = const DiscoveryCard(),
    this.openFor = '',
    this.onAvailability,
    this.onCardChanged,
  });

  final AuthRepository authRepository;
  final AuthUser user;
  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileChanged;
  final MediaPickerService? mediaPickerService;
  final NetworkRepository? networkRepository;
  final UserProfile Function()? latestProfile;
  final DiscoveryCard card;
  final String openFor;
  final VoidCallback? onAvailability;
  final ValueChanged<DiscoveryCard>? onCardChanged;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;

  UserProfile get _profile => widget.latestProfile?.call() ?? widget.profile;

  Future<void> _editSection<T>(
    Widget editor,
    UserProfile Function(T) apply,
  ) async {
    final value = await Navigator.of(context).push<T>(
      MaterialPageRoute<T>(builder: (_) => editor),
    );
    if (mounted && value != null) widget.onProfileChanged(apply(value));
  }

  Widget _section(
    IconData icon,
    String name,
    List<String> items,
    VoidCallback edit,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(name),
      subtitle: Text(
        items.isEmpty ? 'Add details' : items.join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Icon(
        items.isEmpty ? Icons.add_rounded : Icons.edit_outlined,
        size: 19,
      ),
      onTap: edit,
    );
  }

  Future<void> _chooseCard() async {
    final choice = await Navigator.push<DiscoveryCard>(
      context,
      MaterialPageRoute(
        builder: (_) => CardEditor(profile: _profile, card: widget.card),
      ),
    );
    if (mounted && choice != null) widget.onCardChanged?.call(choice);
  }

  Future<void> _openEditProfile(BuildContext context) async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => EditProfileScreen(
          profile: _profile,
          onSectionSaved: widget.onProfileChanged,
          latestProfile: () => _profile,
          mediaPickerService: widget.mediaPickerService,
        ),
      ),
    );
    if (updated != null) {
      widget.onProfileChanged(updated);
    }
  }

  Future<void> _openMediaManager(BuildContext context) async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => ProfileMediaScreen(
          profile: _profile,
          mediaPickerService: widget.mediaPickerService,
        ),
      ),
    );
    if (updated != null) {
      widget.onProfileChanged(updated);
    }
  }

  void _openPublicProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PublicProfileScreen(profile: _profile, localPreview: true),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          user: widget.user,
          profile: _profile,
          onProfileChanged: widget.onProfileChanged,
          authRepository: widget.authRepository,
          networkRepository: widget.networkRepository,
          latestProfile: widget.latestProfile ?? () => widget.profile,
        ),
      ),
    );
  }

  void _openPrivacySettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrivacySettingsScreen(
          profile: _profile,
          onProfileChanged: widget.onProfileChanged,
          onDeleteAccount: widget.authRepository.deleteAccount,
          networkRepository: widget.networkRepository,
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    if (_signingOut) return;
    _signingOut = true;
    try {
      final confirmed = await showDialog<bool>(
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
      }
    } finally {
      _signingOut = false;
    }
  }

  Future<void> _copyHandle(BuildContext context) async {
    final handleText = '@${_profile.effectiveHandle}';
    await Clipboard.setData(ClipboardData(text: handleText));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Handle copied')),
    );
  }

  bool _isLocalMediaPath(String? path) {
    final trimmed = (path ?? '').trim();
    final lower = trimmed.toLowerCase();
    return trimmed.isNotEmpty &&
        !lower.startsWith('https://') &&
        !lower.startsWith('http://');
  }

  Future<void> _deleteMediaSafely(String path) async {
    if (!_isLocalMediaPath(path)) return;
    final picker =
        widget.mediaPickerService ?? MethodChannelMediaPickerService();
    try {
      await picker.deleteMedia(path);
    } catch (_) {
      // Ignore cleanup errors when the file is already absent.
    }
  }

  void _deleteIfUnused(String? oldPath, UserProfile next) {
    if (!_isLocalMediaPath(oldPath)) return;
    final stillUsed = oldPath == next.avatarUrl ||
        oldPath == next.coverUrl ||
        next.galleryPaths.contains(oldPath);
    if (!stillUsed) {
      _deleteMediaSafely(oldPath!);
    }
  }

  void _openLightbox(BuildContext context, int index) {
    var current = _profile;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoGalleryLightbox(
          photos: current.galleryPaths,
          initialIndex: index,
          onSetAsAvatar: (path) {
            final previous = current.avatarUrl;
            current = current.copyWith(avatarUrl: path);
            widget.onProfileChanged(current);
            _deleteIfUnused(previous, current);
          },
          onSetAsCover: (path) {
            final previous = current.coverUrl;
            current = current.copyWith(coverUrl: path);
            widget.onProfileChanged(current);
            _deleteIfUnused(previous, current);
          },
          onRemove: (path) {
            final nextPaths = current.galleryPaths
                .where((item) => item != path)
                .toList(growable: false);
            current = current.copyWith(galleryPaths: nextPaths);
            widget.onProfileChanged(current);
            _deleteIfUnused(path, current);
          },
        ),
      ),
    );
  }

  void _openShareSheet(BuildContext context) {
    final profile = _profile;
    final handle = '@${profile.effectiveHandle}';
    final safeName = profile.displayName.trim().isEmpty
        ? 'NEXORA Member'
        : profile.displayName.trim();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.palette.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Share profile',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.palette.bgSurfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.palette.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      ProfileAvatar(
                        name: safeName,
                        source: profile.avatarUrl,
                        size: 52,
                        fontSize: 20,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              safeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              handle,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            if (profile.headline.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                profile.headline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.palette.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _copyHandle(context);
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text('Copy $handle'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _openPublicProfile(context);
                  },
                  child: const Text('Preview Public Profile'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openCompletionTarget(BuildContext context) {
    final prompt = _profile.nextMissingPrompt;
    if (prompt == 'Add photo' ||
        prompt == 'Add cover' ||
        prompt == 'Add gallery photo') {
      _openMediaManager(context);
    } else {
      _openEditProfile(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final safeName = profile.displayName.trim().isEmpty
        ? 'NEXORA Member'
        : profile.displayName.trim();
    final handle = '@${profile.effectiveHandle}';
    final statusColor = profile.discoveryEnabled
        ? context.palette.success
        : context.palette.textMuted;
    final statusText = profile.discoveryEnabled
        ? 'Visible nearby · Rotating ID'
        : 'Hidden nearby · Tap to turn on';
    final completion = profile.completionPercent;
    final seenTags = <String>{};
    final tags = <String>[
      for (final tag in [...profile.skills, ...profile.interests])
        if (seenTags.add(tag.toLowerCase())) tag,
    ];
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final thumbCacheWidth = (96 * dpr).round();

    return Scaffold(
      backgroundColor: context.palette.bgCanvas,
      appBar: AppBar(
        backgroundColor: context.palette.bgCanvas,
        title: Text(
          handle,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'NexoraPoster',
            fontSize: 25,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Share profile',
            onPressed: () => _openShareSheet(context),
            icon: const Icon(Icons.share_outlined),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => _openSettings(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _ProfileHeroHeader(
            profile: profile,
            safeName: safeName,
            statusColor: statusColor,
            onManageMedia: () => _openMediaManager(context),
            onEditProfile: () => _openEditProfile(context),
            onPreviewPublic: () => _openPublicProfile(context),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  safeName,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontFamily: 'NexoraEditorial',
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    height: 1.12,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HandleCopyPill(
                      handle: handle,
                      onTap: () => _copyHandle(context),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.palette_outlined, size: 17),
                      label: const Text('Frame'),
                      onPressed: () async {
                        final next = await chooseFrame(
                          context,
                          profile.avatarStyle,
                          safeName,
                          profile.avatarUrl,
                        );
                        if (!mounted ||
                            next == null ||
                            next == _profile.avatarStyle) return;
                        widget.onProfileChanged(
                          _profile.copyWith(avatarStyle: next),
                        );
                      },
                    ),
                    if (profile.availabilityTag.isNotEmpty)
                      _QuietTag(label: profile.availabilityTag),
                  ],
                ),
                ConnectionBadge(
                  id: profile.id,
                  localCount:
                      widget.networkRepository?.acceptedConnections.length ?? 0,
                ),
                if (profile.headline.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    profile.headline,
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
                if (profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    profile.bio,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.palette.textPrimary.withOpacity(0.85),
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _AvailabilityPill(
                  dotColor: statusColor,
                  label: statusText,
                  onTap: () => _openPrivacySettings(context),
                ),
                if (!profile.isPublic) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.bgSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.palette.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: context.palette.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Profile is private · Hidden from others',
                          style: TextStyle(
                            color: context.palette.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (completion < 100) ...[
                  const SizedBox(height: 16),
                  _CompletionMeter(
                    percent: completion,
                    nextPrompt: profile.nextMissingPrompt,
                    onTap: () => _openCompletionTarget(context),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                if (widget.onCardChanged != null) ...[
                  _section(
                    Icons.badge_outlined,
                    'Profile identities',
                    [widget.card.label],
                    _chooseCard,
                  ),
                  const Divider(),
                ],
                if (profile.isPublic && widget.onAvailability != null) ...[
                  _section(
                    Icons.timer_outlined,
                    'Availability',
                    [
                      widget.openFor.isEmpty
                          ? 'Open for 10 min'
                          : 'End · ${widget.openFor}',
                    ],
                    widget.onAvailability!,
                  ),
                  const Divider(),
                ],
                _section(
                  Icons.link_rounded,
                  'Social Links',
                  profile.socialLinks.map((l) => l.label).toList(),
                  () => _editSection<List<SocialLink>>(
                    SocialLinksScreen(initialLinks: profile.socialLinks),
                    (links) => _profile.copyWith(socialLinks: links),
                  ),
                ),
                const Divider(),
                _section(
                  Icons.auto_awesome_mosaic_outlined,
                  'Skills & Interests',
                  [
                    ...profile.skills,
                    ...profile.wantedSkills,
                    ...profile.interests,
                  ],
                  () => _editSection<SkillsInterestsResult>(
                    SkillsInterestsScreen(
                      initialOffered: profile.skills,
                      initialWanted: profile.wantedSkills,
                      initialInterests: profile.interests,
                    ),
                    (result) => _profile.copyWith(
                      skills: result.offeredSkills,
                      wantedSkills: result.wantedSkills,
                      interests: result.interests,
                    ),
                  ),
                ),
                const Divider(),
                _section(
                  Icons.work_outline_rounded,
                  'Experience & Education',
                  [
                    ...profile.experiences.map((e) => e.title),
                    ...profile.education.map((e) => e.institution),
                  ],
                  () => _editSection<ExperienceEducationResult>(
                    ExperienceEducationScreen(
                      initialExperiences: profile.experiences,
                      initialEducation: profile.education,
                    ),
                    (result) => _profile.copyWith(
                      experiences: result.experiences,
                      education: result.education,
                    ),
                  ),
                ),
                const Divider(),
                _section(
                  Icons.folder_open_rounded,
                  'Project Showcase',
                  profile.projects.map((p) => p.title).toList(),
                  () => _editSection<List<ProjectEntry>>(
                    ProjectShowcaseScreen(initialProjects: profile.projects),
                    (projects) => _profile.copyWith(projects: projects),
                  ),
                ),
              ],
            ),
          ),
          ProfilePosts(
            author: widget.user.id,
            own: true,
            picker: widget.mediaPickerService,
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'Photos',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontFamily: 'NexoraEditorial',
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _openMediaManager(context),
                  child: Text(
                    'Manage',
                    style: TextStyle(
                      color: context.palette.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (profile.galleryPaths.isNotEmpty)
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: profile.galleryPaths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () => _openLightbox(context, index),
                    child: Container(
                      width: 96,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.palette.borderSubtle),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ProfilePhotoView(
                        source: profile.galleryPaths[index],
                        fit: BoxFit.cover,
                        cacheWidth: thumbCacheWidth,
                      ),
                    ),
                  );
                },
              ),
            )
          else
            SizedBox(
              height: 112,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Material(
                    color: context.palette.bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openMediaManager(context),
                      child: Container(
                        width: MediaQuery.sizeOf(context).width - 32,
                        height: 112,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: context.palette.borderSubtle),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              color: context.palette.textSecondary,
                              size: 24,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add photos',
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Skills & Interests',
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontFamily: 'NexoraEditorial',
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: tags
                        .map((tag) => _QuietTag(label: tag))
                        .toList(growable: false),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          const Divider(height: 1),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: Icon(
              profile.discoveryEnabled
                  ? Icons.radar_rounded
                  : Icons.shield_outlined,
              color: profile.discoveryEnabled
                  ? context.palette.success
                  : context.palette.textSecondary,
            ),
            title: const Text('Discovery Privacy'),
            subtitle: Text(
              profile.discoveryEnabled
                  ? 'Visible · Rotating temporary IDs active'
                  : 'Hidden · Tap to change',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
              ),
            ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: context.palette.textMuted,
            ),
            onTap: () => _openPrivacySettings(context),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: Icon(
              Icons.logout_rounded,
              color: context.palette.textSecondary,
            ),
            title: Text(
              'Sign Out',
              style: TextStyle(color: context.palette.textSecondary),
            ),
            onTap: () => _confirmSignOut(context),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _ProfileHeroHeader extends StatelessWidget {
  const _ProfileHeroHeader({
    required this.profile,
    required this.safeName,
    required this.statusColor,
    required this.onManageMedia,
    required this.onEditProfile,
    required this.onPreviewPublic,
  });

  final UserProfile profile;
  final String safeName;
  final Color statusColor;
  final VoidCallback onManageMedia;
  final VoidCallback onEditProfile;
  final VoidCallback onPreviewPublic;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final coverCacheWidth = (MediaQuery.sizeOf(context).width * dpr).round();
    return SizedBox(
      height: 184,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 16,
            right: 16,
            height: 140,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProfilePhotoView(
                    source: profile.coverUrl,
                    fit: BoxFit.cover,
                    cacheWidth: coverCacheWidth,
                    fallback: const ProfileCoverFallback(),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          context.palette.bgCanvas.withOpacity(0.2),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Material(
                      color: context.palette.bgSurface,
                      shape: const CircleBorder(),
                      child: IconButton(
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: 'Manage photos',
                        onPressed: onManageMedia,
                        icon: Icon(
                          Icons.camera_alt_outlined,
                          size: 20,
                          color: context.palette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 24,
            bottom: 0,
            child: GestureDetector(
              onTap: onManageMedia,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: context.palette.bgCanvas,
                      shape: BoxShape.circle,
                    ),
                    child: FramedPortrait(
                      style: profile.avatarStyle,
                      onManage: onManageMedia,
                      name: safeName,
                      source: profile.avatarUrl,
                    ),
                  ),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: context.palette.bgCanvas,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 4,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: context.palette.primary,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onEditProfile,
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.palette.borderSubtle),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Edit Profile',
                        style: TextStyle(
                          color: context.palette.bgSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: context.palette.bgSurfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onPreviewPublic,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.palette.borderSubtle),
                      ),
                      child: Tooltip(
                        message: 'Preview Public',
                        child: Icon(
                          Icons.visibility_outlined,
                          size: 18,
                          color: context.palette.textSecondary,
                        ),
                      ),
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

class _HandleCopyPill extends StatelessWidget {
  const _HandleCopyPill({required this.handle, required this.onTap});

  final String handle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  handle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Icon(
                Icons.copy_rounded,
                size: 13,
                color: context.palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvailabilityPill extends StatelessWidget {
  const _AvailabilityPill({
    required this.dotColor,
    required this.label,
    required this.onTap,
  });

  final Color dotColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.bgSurface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: context.palette.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletionMeter extends StatelessWidget {
  const _CompletionMeter({
    required this.percent,
    required this.nextPrompt,
    required this.onTap,
  });

  final int percent;
  final String nextPrompt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final factor = (percent / 100).clamp(0.0, 1.0).toDouble();
    return Material(
      color: context.palette.accent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Profile $percent% complete',
                      style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (nextPrompt.isNotEmpty)
                    Text(
                      '$nextPrompt →',
                      style: TextStyle(
                        color: context.palette.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 7,
                decoration: BoxDecoration(
                  color: context.palette.bgSurface.withOpacity(.76),
                  borderRadius: BorderRadius.circular(999),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: factor,
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.palette.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuietTag extends StatelessWidget {
  const _QuietTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: context.palette.bgSurfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.palette.borderSubtle),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          color: context.palette.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
