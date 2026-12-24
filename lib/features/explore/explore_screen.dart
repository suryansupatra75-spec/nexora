import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import 'domain/explore_models.dart';
import 'presentation/create_opportunity_screen.dart';
import 'presentation/opportunity_detail_screen.dart';
import 'presentation/skill_exchange_screen.dart';

/// Tab 2: Explore — calm Opportunity Radar with bookmarking and filters.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.currentUserId,
    required this.currentUserName,
    required this.exploreRepository,
  });

  final String currentUserId;
  final String currentUserName;
  final ExploreRepository exploreRepository;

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
        ),
      ),
    );
  }

  Future<void> _toggleSaved(Opportunity opp, bool wasSaved) async {
    await widget.exploreRepository.toggleSaved(opp.id);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(wasSaved ? 'Removed from saved' : 'Saved'),
        duration: const Duration(seconds: 2),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            widget.exploreRepository.toggleSaved(opp.id);
          },
        ),
      ),
    );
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
          opp.tags.any((t) => t.toLowerCase().contains(query));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: NexoraColors.textSecondary,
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: NexoraColors.textMuted,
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
                  selectedColor: NexoraColors.secondary.withOpacity(0.18),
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
                  selectedColor: NexoraColors.primary.withOpacity(0.18),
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
                        ? NexoraColors.primaryHover
                        : NexoraColors.textSecondary,
                  ),
                  label: const Text('Saved'),
                  showCheckmark: false,
                  selected: _savedOnly,
                  selectedColor: NexoraColors.primary.withOpacity(0.18),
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
            height: 38,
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
          Expanded(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: _savedOnly
                        ? NexoraStateCard(
                            icon: Icons.bookmark_outline_rounded,
                            title: 'No saved opportunities',
                            message:
                                'Bookmark posts you want to revisit later.',
                            accentColor: NexoraColors.primary,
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
                            accentColor: NexoraColors.primary,
                            actionLabel: 'Create Opportunity',
                            onAction: _openCreate,
                          ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final opp = filtered[index];
                      final isNeed = opp.kind == OpportunityKind.need;
                      final badgeBg = isNeed
                          ? NexoraColors.secondary.withOpacity(0.14)
                          : NexoraColors.primary.withOpacity(0.14);
                      final badgeFg = isNeed
                          ? const Color(0xFFA78BFA)
                          : NexoraColors.primaryHover;
                      final isMine = opp.authorId == widget.currentUserId;
                      final hasInterest = interested.contains(opp.id);
                      final isSaved = saved.contains(opp.id);
                      final visibleTags = opp.tags.take(3).toList();

                      return Material(
                        color: NexoraColors.bgSurface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => OpportunityDetailScreen(
                                  opportunity: opp,
                                  currentUserId: widget.currentUserId,
                                  repository: widget.exploreRepository,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: NexoraColors.borderSubtle,
                              ),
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
                                    '${opp.category} · '
                                    '${_formatTimeAgo(opp.createdAt)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: NexoraColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: isSaved
                                      ? 'Remove bookmark'
                                      : 'Save opportunity',
                                  onPressed: () => _toggleSaved(opp, isSaved),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  ),
                                  icon: Icon(
                                    isSaved
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    size: 20,
                                    color: isSaved
                                        ? NexoraColors.primary
                                        : NexoraColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              opp.title,
                              style: const TextStyle(
                                color: NexoraColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              opp.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: NexoraColors.textSecondary,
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
                                          color: NexoraColors.bgSurfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          t,
                                          style: const TextStyle(
                                            color: NexoraColors.textSecondary,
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
                                    color: NexoraColors.bgSurfaceElevated,
                                    border: Border.all(
                                      color: NexoraColors.borderSubtle,
                                    ),
                                  ),
                                  child: Text(
                                    _initialOf(opp.authorName),
                                    style: const TextStyle(
                                      color: NexoraColors.textPrimary,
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
                                    style: const TextStyle(
                                      color: NexoraColors.textSecondary,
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
                                          onPressed: () {
                                            widget.exploreRepository
                                                .toggleInterest(
                                              currentUserId:
                                                  widget.currentUserId,
                                              opportunityId: opp.id,
                                            );
                                          },
                                          child: const Text('Interested'),
                                        )
                                      : ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            minimumSize: const Size(0, 36),
                                            elevation: 0,
                                            backgroundColor: NexoraColors
                                                .primary
                                                .withOpacity(0.16),
                                            foregroundColor:
                                                NexoraColors.primaryHover,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          onPressed: () {
                                            widget.exploreRepository
                                                .toggleInterest(
                                              currentUserId:
                                                  widget.currentUserId,
                                              opportunityId: opp.id,
                                            );
                                          },
                                          child: const Text('Express Interest'),
                                        ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
