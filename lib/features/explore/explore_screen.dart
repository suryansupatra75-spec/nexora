import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/widgets/micro_motion.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import 'domain/explore_models.dart';
import 'presentation/create_opportunity_screen.dart';
import 'presentation/opportunity_detail_screen.dart';
import 'presentation/skill_exchange_screen.dart';
import 'presentation/team_finder_screen.dart';

/// Tab 2: Opportunity Radar — editorial browsable feed with bookmarks and filters.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.currentUserId,
    required this.currentUserName,
    required this.exploreRepository,
    this.onAuthorTap,
    this.onSkillsChanged,
  });

  final String currentUserId;
  final String currentUserName;
  final ExploreRepository exploreRepository;
  final void Function(String authorId, String authorName)? onAuthorTap;
  final void Function(List<String> canTeach, List<String> wantToLearn)?
      onSkillsChanged;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const List<String> _categories = [
    'All',
    'Tech',
    'Design',
    'Startups',
    'AI',
    'Study',
    'Freelance',
    'Collaboration',
  ];

  final _searchController = TextEditingController();
  OpportunityKind? _kindFilter;
  bool _savedOnly = false;
  String _categoryFilter = 'All';
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.exploreRepository.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        action: action,
      ),
    );
  }

  void _openCreate() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateOpportunityScreen(
          authorId: widget.currentUserId,
          authorName: widget.currentUserName,
          repository: widget.exploreRepository,
        ),
      ),
    );
  }

  void _openSkillExchange() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SkillExchangeScreen(
          repository: widget.exploreRepository,
          currentUserId: widget.currentUserId,
          onSkillsChanged: widget.onSkillsChanged,
        ),
      ),
    );
  }

  Future<void> _toggleSaved(Opportunity opp, bool wasSaved) async {
    try {
      await widget.exploreRepository.toggleSaved(opp.id);
      _showSnack(
        wasSaved ? 'Removed from saved' : 'Saved',
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await widget.exploreRepository.toggleSaved(opp.id);
            } on ExploreFailure catch (e) {
              _showSnack(e.message);
            } catch (_) {
              _showSnack('Could not update bookmark.');
            }
          },
        ),
      );
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not update bookmark.');
    }
  }

  Future<void> _toggleInterest(Opportunity opp) async {
    try {
      await widget.exploreRepository.toggleInterest(
        currentUserId: widget.currentUserId,
        opportunityId: opp.id,
      );
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not update interest.');
    }
  }

  String _formatTimeAgo(DateTime createdAt) {
    final diff = DateTime.now().toUtc().difference(createdAt.toUtc());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  String _initialOf(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final saved = widget.exploreRepository.savedOpportunityIds;
    final interested = widget.exploreRepository.expressedInterestIds;

    final filtered = widget.exploreRepository.opportunities.where((opp) {
      if (_savedOnly && !saved.contains(opp.id)) return false;
      if (!_savedOnly && _kindFilter != null && opp.kind != _kindFilter) {
        return false;
      }
      if (_categoryFilter != 'All' && opp.category != _categoryFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return opp.title.toLowerCase().contains(query) ||
          opp.description.toLowerCase().contains(query) ||
          opp.authorName.toLowerCase().contains(query) ||
          opp.category.toLowerCase().contains(query) ||
          opp.tags.any((t) => t.toLowerCase().contains(query));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: context.palette.textSecondary,
            ),
            onPressed: _openSkillExchange,
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('Skills'),
          ),
          IconButton(
            tooltip: 'Create Opportunity',
            onPressed: _openCreate,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: context.palette.accent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.palette.textPrimary),
                boxShadow: [
                  BoxShadow(
                    color: context.palette.primary,
                    offset: const Offset(3, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Opportunity Radar',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 31,
                            fontFamily: 'NexoraPoster',
                            fontWeight: FontWeight.w700,
                            height: 1.04,
                            letterSpacing: -1.1,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Find a collaborator or offer what you do best.',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/images/nexora_editorial_exchange.jpg',
                      width: 104,
                      height: 92,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) => Container(
                        width: 104,
                        height: 92,
                        color: context.palette.primary,
                        child: Icon(
                          Icons.campaign_outlined,
                          color: context.palette.bgSurface,
                          size: 33,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.groups_outlined),
              label: const Text('Team Finder'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TeamFinderScreen(
                    userId: widget.currentUserId,
                    repository: widget.exploreRepository,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: context.palette.textMuted,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: context.palette.textMuted,
                        ),
                      ),
                hintText: 'Search opportunities, skills...',
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  showCheckmark: false,
                  selected: !_savedOnly && _kindFilter == null,
                  onSelected: (_) => setState(() {
                    _savedOnly = false;
                    _kindFilter = null;
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('I NEED'),
                  showCheckmark: false,
                  selected: !_savedOnly && _kindFilter == OpportunityKind.need,
                  selectedColor: context.palette.accent,
                  onSelected: (_) => setState(() {
                    _savedOnly = false;
                    _kindFilter = OpportunityKind.need;
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('I OFFER'),
                  showCheckmark: false,
                  selected: !_savedOnly && _kindFilter == OpportunityKind.offer,
                  selectedColor: context.palette.primary.withOpacity(0.18),
                  onSelected: (_) => setState(() {
                    _savedOnly = false;
                    _kindFilter = OpportunityKind.offer;
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: Icon(
                    _savedOnly
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 15,
                    color: _savedOnly
                        ? context.palette.primaryHover
                        : context.palette.textSecondary,
                  ),
                  label: const Text('Saved'),
                  showCheckmark: false,
                  selected: _savedOnly,
                  selectedColor: context.palette.primary.withOpacity(0.18),
                  onSelected: (_) => setState(() {
                    _savedOnly = true;
                    _kindFilter = null;
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = _categories[index];
                return FilterChip(
                  label: Text(category),
                  showCheckmark: false,
                  selected: _categoryFilter == category,
                  onSelected: (_) => setState(() => _categoryFilter = category),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _savedOnly
                  ? NexoraStateCard(
                      icon: Icons.bookmark_outline_rounded,
                      title: 'No saved opportunities',
                      message: 'Bookmark posts you want to revisit later.',
                      accentColor: context.palette.primary,
                      actionLabel: 'Browse All',
                      onAction: () => setState(() {
                        _savedOnly = false;
                        _kindFilter = null;
                      }),
                    )
                  : NexoraStateCard(
                      icon: Icons.explore_outlined,
                      title: 'No opportunities yet',
                      message: 'Share what you need or offer to connect '
                          'with people nearby.',
                      accentColor: context.palette.primary,
                      actionLabel: 'Create Opportunity',
                      onAction: _openCreate,
                    ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final opp = filtered[index];
                final isNeed = opp.kind == OpportunityKind.need;
                final badgeBg = isNeed
                    ? context.palette.accent
                    : context.palette.primary.withOpacity(0.12);
                final badgeFg = isNeed
                    ? context.palette.textPrimary
                    : context.palette.primary;
                final isMine = opp.authorId == widget.currentUserId;
                final hasInterest = interested.contains(opp.id);
                final isSaved = saved.contains(opp.id);
                final visibleTags = opp.tags.take(3).toList();

                return _OpportunityCard(
                  opp: opp,
                  badgeBg: badgeBg,
                  badgeFg: badgeFg,
                  isNeed: isNeed,
                  isMine: isMine,
                  hasInterest: hasInterest,
                  isSaved: isSaved,
                  visibleTags: visibleTags,
                  timeAgo: _formatTimeAgo(opp.createdAt),
                  authorInitial: _initialOf(opp.authorName),
                  onOpenDetail: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OpportunityDetailScreen(
                          opportunity: opp,
                          currentUserId: widget.currentUserId,
                          repository: widget.exploreRepository,
                          onAuthorTap: widget.onAuthorTap,
                        ),
                      ),
                    );
                  },
                  onToggleSaved: () => _toggleSaved(opp, isSaved),
                  onToggleInterest: () => _toggleInterest(opp),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({
    required this.opp,
    required this.badgeBg,
    required this.badgeFg,
    required this.isNeed,
    required this.isMine,
    required this.hasInterest,
    required this.isSaved,
    required this.visibleTags,
    required this.timeAgo,
    required this.authorInitial,
    required this.onOpenDetail,
    required this.onToggleSaved,
    required this.onToggleInterest,
  });

  final Opportunity opp;
  final Color badgeBg;
  final Color badgeFg;
  final bool isNeed;
  final bool isMine;
  final bool hasInterest;
  final bool isSaved;
  final List<String> visibleTags;
  final String timeAgo;
  final String authorInitial;
  final VoidCallback onOpenDetail;
  final VoidCallback onToggleSaved;
  final VoidCallback onToggleInterest;

  @override
  Widget build(BuildContext context) {
    final bookmarkIcon =
        isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded;
    final bookmarkColor =
        isSaved ? context.palette.primary : context.palette.textMuted;

    return PressFeedback(
      child: Material(
        color: context.palette.bgSurface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onOpenDetail,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.palette.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isNeed ? 'I NEED' : 'I OFFER',
                        style: TextStyle(
                          color: badgeFg,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${opp.category} · $timeAgo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.palette.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isSaved ? 'Remove bookmark' : 'Save opportunity',
                      onPressed: onToggleSaved,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      icon: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        child: Icon(
                          bookmarkIcon,
                          key: ValueKey(isSaved),
                          size: 20,
                          color: bookmarkColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  opp.title,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontFamily: 'NexoraEditorial',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    letterSpacing: -.45,
                  ),
                ),
                const SizedBox(height: 5),
                ExpandableCopy(
                  key: ValueKey(opp.id),
                  text: opp.description,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                if (visibleTags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: visibleTags
                        .map(
                          (t) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: context.palette.bgSurfaceElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              t,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.palette.bgSurfaceElevated,
                        border: Border.all(color: context.palette.borderSubtle),
                      ),
                      child: Text(
                        authorInitial,
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        opp.authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (!isMine) ...[
                      const SizedBox(width: 8),
                      hasInterest
                          ? OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              onPressed: onToggleInterest,
                              child: const Text('Interested'),
                            )
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                elevation: 0,
                                backgroundColor:
                                    context.palette.primary.withOpacity(0.12),
                                foregroundColor: context.palette.primaryHover,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: onToggleInterest,
                              child: const Text('Express Interest'),
                            ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
