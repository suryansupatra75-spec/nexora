import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import 'domain/explore_models.dart';
import 'presentation/create_opportunity_screen.dart';
import 'presentation/skill_exchange_screen.dart';

/// Tab 2: Explore — Opportunity Radar matching Stitch (`NEXORA - Explore`).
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

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.exploreRepository.opportunities.where((opp) {
      if (_kindFilter != null && opp.kind != _kindFilter) return false;
      if (_categoryFilter != 'All' && opp.category != _categoryFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return opp.title.toLowerCase().contains(query) ||
          opp.description.toLowerCase().contains(query) ||
          opp.tags.any((t) => t.toLowerCase().contains(query));
    }).toList();

    final interested = widget.exploreRepository.expressedInterestIds;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore'),
        actions: [
          TextButton.icon(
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
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search opportunities, skills...',
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _kindFilter == null,
                  onSelected: (_) => setState(() => _kindFilter = null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('I NEED'),
                  selected: _kindFilter == OpportunityKind.need,
                  selectedColor: NexoraColors.secondary.withOpacity(0.24),
                  onSelected: (_) => setState(
                    () => _kindFilter = OpportunityKind.need,
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('I OFFER'),
                  selected: _kindFilter == OpportunityKind.offer,
                  selectedColor: NexoraColors.primary.withOpacity(0.24),
                  onSelected: (_) => setState(
                    () => _kindFilter = OpportunityKind.offer,
                  ),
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
                  selected: _categoryFilter == category,
                  onSelected: (_) =>
                      setState(() => _categoryFilter = category),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: NexoraStateCard(
                      icon: Icons.explore_rounded,
                      title: 'No opportunities yet',
                      message:
                          'Publish an I NEED or I OFFER post to find collaborators, mentors, or clients.',
                      accentColor: NexoraColors.secondary,
                      actionLabel: 'Create Opportunity',
                      onAction: _openCreate,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final opp = filtered[index];
                      final isNeed = opp.kind == OpportunityKind.need;
                      final badgeColor = isNeed
                          ? NexoraColors.secondary
                          : NexoraColors.primary;
                      final isMine = opp.authorId == widget.currentUserId;
                      final hasInterest = interested.contains(opp.id);

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      isNeed ? 'I NEED' : 'I OFFER',
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    opp.category,
                                    style: const TextStyle(
                                      color: NexoraColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                opp.title,
                                style: const TextStyle(
                                  color: NexoraColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                opp.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: NexoraColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              if (opp.tags.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: opp.tags
                                      .map(
                                        (t) => Chip(
                                          label: Text(
                                            t,
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      opp.authorName,
                                      style: const TextStyle(
                                        color: NexoraColors.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  if (!isMine)
                                    hasInterest
                                        ? OutlinedButton(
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
                                            onPressed: () {
                                              widget.exploreRepository
                                                  .toggleInterest(
                                                currentUserId:
                                                    widget.currentUserId,
                                                opportunityId: opp.id,
                                              );
                                            },
                                            child: const Text(
                                              'Express Interest',
                                            ),
                                          ),
                                ],
                              ),
                            ],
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
