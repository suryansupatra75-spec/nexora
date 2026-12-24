import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/explore_models.dart';

/// Screen 20 — Full Opportunity Detail View with bookmark & share summary.
class OpportunityDetailScreen extends StatefulWidget {
  const OpportunityDetailScreen({
    super.key,
    required this.opportunity,
    required this.currentUserId,
    required this.repository,
  });

  final Opportunity opportunity;
  final String currentUserId;
  final ExploreRepository repository;

  @override
  State<OpportunityDetailScreen> createState() =>
      _OpportunityDetailScreenState();
}

class _OpportunityDetailScreenState extends State<OpportunityDetailScreen> {
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.repository.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _copySummary() {
    final opp = widget.opportunity;
    final prefix = opp.kind == OpportunityKind.need ? 'I NEED' : 'I OFFER';
    final text = '[$prefix] ${opp.title}\n${opp.description}\n— '
        '${opp.authorName} on NEXORA';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Opportunity copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final opp = widget.opportunity;
    final isNeed = opp.kind == OpportunityKind.need;
    final badgeColor = isNeed ? NexoraColors.secondary : NexoraColors.primary;
    final isMine = opp.authorId == widget.currentUserId;
    final isSaved = widget.repository.savedOpportunityIds.contains(opp.id);
    final isInterested =
        widget.repository.expressedInterestIds.contains(opp.id);
    final initial =
        opp.authorName.isNotEmpty ? opp.authorName[0].toUpperCase() : 'N';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Opportunity'),
        actions: [
          IconButton(
            tooltip: isSaved ? 'Remove bookmark' : 'Save opportunity',
            onPressed: () => widget.repository.toggleSaved(opp.id),
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: isSaved ? NexoraColors.primary : NexoraColors.textPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Copy summary',
            onPressed: _copySummary,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.14),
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
              const SizedBox(width: 10),
              Text(
                opp.category,
                style: const TextStyle(
                  color: NexoraColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            opp.title,
            style: const TextStyle(
              color: NexoraColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            opp.description,
            style: const TextStyle(
              color: NexoraColors.textSecondary,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          if (opp.tags.isNotEmpty) ...[
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: opp.tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: NexoraColors.bgSurfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: NexoraColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: NexoraColors.bgSurfaceElevated,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: NexoraColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      opp.authorName,
                      style: const TextStyle(
                        color: NexoraColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      opp.visibleNearby
                          ? 'Visible to nearby members'
                          : 'Feed only',
                      style: const TextStyle(
                        color: NexoraColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: isMine
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: isInterested
                    ? OutlinedButton(
                        onPressed: () => widget.repository.toggleInterest(
                          currentUserId: widget.currentUserId,
                          opportunityId: opp.id,
                        ),
                        child: const Text('Interested · Tap to withdraw'),
                      )
                    : ElevatedButton(
                        onPressed: () => widget.repository.toggleInterest(
                          currentUserId: widget.currentUserId,
                          opportunityId: opp.id,
                        ),
                        child: const Text('Express Interest'),
                      ),
              ),
            ),
    );
  }
}
