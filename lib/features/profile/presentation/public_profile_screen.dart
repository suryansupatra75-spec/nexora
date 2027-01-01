import '../../../core/storage/offline_bundle.dart';
import '../../network/presentation/offline_exchange.dart';
import 'dart:async';
import '../../../core/storage/offline_profiles.dart';
import 'package:flutter/material.dart';
import 'package:nexora/core/widgets/nexora_refresh.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/supabase/supabase_profile_sync.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../nearby/widgets/nearby_user_card.dart';
import '../domain/profile_sections.dart';
import '../domain/user_profile.dart';
import 'photo_gallery_lightbox.dart';
import 'profile_photo_view.dart';
import 'profile_posts.dart';
import 'profile_identity.dart';

/// Screen 07 — Public User Profile.
/// Never exposes private emails, phone numbers, hidden links, or location.
class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.profile,
    this.localPreview = false,
    this.photoChanges,
    this.latestThumbnail,
    this.connectionState = NearbyConnectionState.none,
    this.onConnect,
    this.onDecline,
    this.onMessage,
    this.onSafetyMenu,
  });

  final UserProfile profile;
  final bool localPreview;
  final Stream<void>? photoChanges;
  final String? Function()? latestThumbnail;
  final NearbyConnectionState connectionState;
  final VoidCallback? onConnect;
  final VoidCallback? onDecline;
  final VoidCallback? onMessage;
  final VoidCallback? onSafetyMenu;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  UserProfile? _hydrated;
  OfflineBundle? _nearby;
  Future<void> _readNearby() async {
    if (widget.localPreview ||
        connectionState != NearbyConnectionState.connected) return;
    final viewer = NearbyAutoSync.viewer;
    final author = widget.profile.id;
    final value = await OfflineBundle.load(viewer, author);
    if (mounted &&
        widget.profile.id == author &&
        viewer == NearbyAutoSync.viewer &&
        connectionState == NearbyConnectionState.connected) {
      setState(() => _nearby = value);
    }
  }

  DateTime? _saved;
  int? _count;
  int _loadId = 0;
  Timer? _retry;
  @override
  void dispose() {
    _retry?.cancel();
    NearbyAutoSync.revision.removeListener(_readNearby);
    super.dispose();
  }

  UserProfile get profile {
    final card = _nearby?.forPeer(widget.profile.id);
    if (card == null || (_hydrated != null && _saved == null)) {
      return _hydrated ?? widget.profile;
    }
    return card.copyWith(avatarUrl: card.avatarUrl ?? widget.profile.avatarUrl);
  }

  NearbyConnectionState get connectionState => widget.connectionState;
  VoidCallback? get onConnect => widget.onConnect;
  VoidCallback? get onDecline => widget.onDecline;
  VoidCallback? get onMessage => widget.onMessage;
  VoidCallback? get onSafetyMenu => widget.onSafetyMenu;

  @override
  void initState() {
    super.initState();
    NearbyAutoSync.revision.addListener(_readNearby);
    _readNearby();
    _hydrateFromSupabase();
  }

  @override
  void didUpdateWidget(covariant PublicProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id ||
        oldWidget.connectionState != widget.connectionState) {
      _nearby = null;
      _readNearby();
      _hydrated = null;
      _saved = null;
      _count = null;
      _hydrateFromSupabase();
    }
  }

  Future<void> _hydrateFromSupabase() async {
    _retry?.cancel();
    if (widget.localPreview || !SupabaseConfig.isInitialized) return;
    final current = widget.profile;
    final request = ++_loadId;
    final shelf = OfflineProfiles(OfflineProfiles.account, current.id);
    if (connectionState == NearbyConnectionState.connected && shelf.valid) {
      var online = false;
      await shelf.load(current, (p, saved, count) {
        online = saved == null;
        if (mounted &&
            request == _loadId &&
            widget.profile.id == p.id &&
            connectionState == NearbyConnectionState.connected) {
          setState(() {
            _hydrated = p;
            _saved = saved;
            _count = count;
          });
        }
      });
      if (!online && mounted && request == _loadId) {
        _retry = Timer(const Duration(minutes: 1), _hydrateFromSupabase);
      }
      return;
    }
    if (connectionState == NearbyConnectionState.connected && !shelf.valid) {
      return;
    }
    if (current.roleLabel.endsWith(' card') &&
        connectionState != NearbyConnectionState.connected) return;
    final sync = SupabaseProfileSync(client: Supabase.instance.client);
    final remote = await sync.fetchPeerProfile(fallback: current);
    if (mounted &&
        request == _loadId &&
        widget.profile.id == current.id &&
        (!current.roleLabel.endsWith(' card') ||
            connectionState == NearbyConnectionState.connected)) {
      setState(() => _hydrated = remote);
    }
  }

  void _openReadOnlyLightbox(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoGalleryLightbox(
          photos: profile.galleryPaths,
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trimmedName = profile.displayName.trim();
    final safeName = trimmedName.isEmpty ? 'NEXORA Member' : trimmedName;
    final isConnected = connectionState == NearbyConnectionState.connected;
    final isIncoming = connectionState == NearbyConnectionState.incoming;
    final canTapConnect =
        connectionState == NearbyConnectionState.none || isIncoming;
    final pills = <String>[
      if (profile.availabilityTag.isNotEmpty) profile.availabilityTag,
      if (profile.roleLabel.isNotEmpty) profile.roleLabel,
      if (profile.statusLabel.isNotEmpty) profile.statusLabel,
    ];
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final thumbCacheWidth = (96 * dpr).round();
    final coverCacheWidth = (MediaQuery.sizeOf(context).width * dpr).round();

    return Scaffold(
      backgroundColor: context.palette.bgCanvas,
      appBar: AppBar(
        backgroundColor: context.palette.bgCanvas,
        title: Text(safeName),
        actions: [
          if (onSafetyMenu != null)
            IconButton(
              tooltip: 'Report or block user',
              onPressed: onSafetyMenu,
              icon: const Icon(Icons.more_vert_rounded),
            ),
        ],
      ),
      body: NexoraRefresh(
        onRefresh: _hydrateFromSupabase,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            SizedBox(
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
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 24,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: context.palette.bgCanvas,
                        shape: BoxShape.circle,
                      ),
                      child: StreamBuilder<void>(
                        stream: widget.photoChanges,
                        builder: (context, _) {
                          final thumb = widget.latestThumbnail?.call();
                          final photo = profile.avatarUrl;
                          final hd = photo?.startsWith('https://') ?? false;
                          return FramedPortrait(
                            style: profile.avatarStyle,
                            name: safeName,
                            source: hd ? photo : thumb ?? photo,
                            thumbnail: thumb,
                            size: 80,
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    safeName,
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontFamily: 'NexoraEditorial',
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${profile.effectiveHandle}',
                    style: TextStyle(
                      color: context.palette.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  if (profile.isPublic && (isConnected || widget.localPreview))
                    ConnectionBadge(
                      id: profile.id,
                      direct: isConnected,
                      localCount: _count,
                    ),
                  if (_saved != null)
                    Text(
                      'Saved offline · ${MaterialLocalizations.of(context).formatShortDate(_saved!)}',
                    ),
                  if (profile.isPublic && profile.headline.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      profile.headline,
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                  if (profile.isPublic && pills.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: pills
                          .map((label) => _QuietPill(label: label))
                          .toList(growable: false),
                    ),
                  ],
                  if (isIncoming) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.palette.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: context.palette.primary.withOpacity(0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$safeName sent you a connection request',
                            style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: onConnect,
                                  child: const Text('Accept'),
                                ),
                              ),
                              if (onDecline != null) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: onDecline,
                                    child: const Text('Decline'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (!isIncoming)
                    Row(
                      children: [
                        Expanded(
                          child: canTapConnect
                              ? ElevatedButton(
                                  onPressed: onConnect,
                                  child: const Text('Connect'),
                                )
                              : OutlinedButton(
                                  onPressed: null,
                                  child: Text(
                                    isConnected ? 'Connected' : 'Pending',
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isConnected ? onMessage : null,
                            icon: Icon(
                              isConnected
                                  ? Icons.chat_bubble_outline_rounded
                                  : Icons.lock_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Message'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (!profile.isPublic)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.palette.bgSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.palette.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        color: context.palette.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'This profile is private. '
                          'Only basic identity is shown.',
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (isConnected)
                ProfilePosts(
                  author: profile.id,
                  nearbyPhotos: _nearby?.photos,
                ),
              if ((widget.localPreview || isConnected) &&
                  profile.galleryPaths.isNotEmpty) ...[
                const SizedBox(height: 22),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: _SectionTitle('Photos'),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 112,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: profile.galleryPaths.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () => _openReadOnlyLightbox(context, index),
                        child: Container(
                          width: 96,
                          height: 112,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: context.palette.borderSubtle),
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
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (profile.showBio && profile.bio.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      const _SectionTitle('About'),
                      const SizedBox(height: 8),
                      Text(
                        profile.bio,
                        style: TextStyle(
                          color: context.palette.textPrimary.withOpacity(0.85),
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ],
                    ProfilePortfolio(profile: profile),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ProfilePortfolio extends StatelessWidget {
  const ProfilePortfolio({super.key, required this.profile});
  final UserProfile profile;

  Future<void> _copyLink(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!profile.isPublic) return const SizedBox.shrink();
    final visibleLinks = profile.publicSocialLinks;
    final visibleProjects = profile.publicProjects;
    final hasExperience = profile.showExperience &&
        (profile.experienceSummary.isNotEmpty ||
            profile.experiences.isNotEmpty ||
            profile.education.isNotEmpty);
    final seenSkills = <String>{
      for (final skill in profile.skills) skill.toLowerCase(),
    };
    final uniqueInterests = <String>[
      for (final interest in profile.interests)
        if (!seenSkills.contains(interest.toLowerCase())) interest,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (profile.skills.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Skills'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: profile.skills
                .map((skill) => _QuietPill(label: skill))
                .toList(growable: false),
          ),
        ],
        if (profile.wantedSkills.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Learning'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final skill in profile.wantedSkills)
                _QuietPill(label: skill),
            ],
          ),
        ],
        if (uniqueInterests.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Interests'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: uniqueInterests
                .map((interest) => _QuietPill(label: interest))
                .toList(growable: false),
          ),
        ],
        if (hasExperience) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Experience & Education'),
          const SizedBox(height: 8),
          if (profile.experienceSummary.isNotEmpty) ...[
            Text(
              profile.experienceSummary,
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
          ],
          for (final exp in profile.experiences) _ExperienceCard(entry: exp),
          for (final edu in profile.education) _EducationCard(entry: edu),
        ],
        if (visibleProjects.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Projects'),
          const SizedBox(height: 8),
          for (final project in visibleProjects)
            _ProjectCard(
              entry: project,
              onCopyUrl: (url) => _copyLink(context, url),
            ),
        ],
        if (visibleLinks.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Social Links'),
          const SizedBox(height: 8),
          const Divider(height: 1),
          for (var i = 0; i < visibleLinks.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.link_rounded,
                color: context.palette.textSecondary,
              ),
              title: Text(visibleLinks[i].label),
              subtitle: Text(
                '${visibleLinks[i].platform.label}'
                ' · ${visibleLinks[i].url}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Icon(
                Icons.copy_rounded,
                size: 16,
                color: context.palette.textMuted,
              ),
              onTap: () => _copyLink(context, visibleLinks[i].url),
            ),
          ],
          const Divider(height: 1),
        ],
      ],
    );
  }
}

class _ExperienceCard extends StatelessWidget {
  const _ExperienceCard({required this.entry});
  final ExperienceEntry entry;

  @override
  Widget build(BuildContext context) {
    final period = formatDateRange(
      entry.startDate,
      entry.endDate,
      isCurrent: entry.isCurrent,
    );
    final subtitleParts = <String>[
      if (entry.organization.trim().isNotEmpty) entry.organization.trim(),
      if (period.isNotEmpty) period,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.palette.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.title,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitleParts.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitleParts.join(' · '),
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            if (entry.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                entry.description,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EducationCard extends StatelessWidget {
  const _EducationCard({required this.entry});
  final EducationEntry entry;

  @override
  Widget build(BuildContext context) {
    final years = formatDateRange(entry.startYear, entry.endYear);
    final details = <String>[
      if (entry.program.trim().isNotEmpty) entry.program.trim(),
      if (years.isNotEmpty) years,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.palette.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.institution,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                details,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.entry, required this.onCopyUrl});
  final ProjectEntry entry;
  final ValueChanged<String> onCopyUrl;

  @override
  Widget build(BuildContext context) {
    final primaryUrl =
        entry.projectUrl.isNotEmpty ? entry.projectUrl : entry.repoUrl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: primaryUrl.isNotEmpty ? () => onCopyUrl(primaryUrl) : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.palette.bgSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.title,
                      style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (primaryUrl.isNotEmpty)
                    Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: context.palette.textMuted,
                    ),
                ],
              ),
              if (entry.roleLabel.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  entry.roleLabel,
                  style: TextStyle(
                    color: context.palette.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
              if (entry.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  entry.description,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              if (entry.projectUrl.isNotEmpty || entry.repoUrl.isNotEmpty)
                Wrap(
                  children: [
                    if (entry.projectUrl.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => onCopyUrl(entry.projectUrl),
                        icon: const Icon(Icons.copy, size: 15),
                        label: const Text('Copy project link'),
                      ),
                    if (entry.repoUrl.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => onCopyUrl(entry.repoUrl),
                        icon: const Icon(Icons.code, size: 16),
                        label: const Text('Copy repository'),
                      ),
                  ],
                ),
              if (entry.technologies.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: entry.technologies
                      .map((tech) => _QuietPill(label: tech))
                      .toList(growable: false),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.palette.textPrimary,
        fontFamily: 'NexoraEditorial',
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    );
  }
}

class _QuietPill extends StatelessWidget {
  const _QuietPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.palette.bgSurfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.palette.borderSubtle),
      ),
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
