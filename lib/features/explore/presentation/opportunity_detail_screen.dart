import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/explore_models.dart';
import 'create_opportunity_screen.dart';

/// Screen 20 — Full Opportunity Detail View with edit/delete, bookmark & share.
class OpportunityDetailScreen extends StatefulWidget {
  const OpportunityDetailScreen({
    super.key,
    required this.opportunity,
    required this.currentUserId,
    required this.repository,
    this.onAuthorTap,
  });

  final Opportunity opportunity;
  final String currentUserId;
  final ExploreRepository repository;
  final void Function(String authorId, String authorName)? onAuthorTap;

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

  Opportunity? _liveOpportunity() {
    for (final item in widget.repository.opportunities) {
      if (item.id == widget.opportunity.id) return item;
    }
    return null;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  void _copySummary(Opportunity opp) {
    final prefix = opp.kind == OpportunityKind.need ? 'I NEED' : 'I OFFER';
    final text = '[$prefix] ${opp.title}\n${opp.description}\n— '
        '${opp.authorName} on NEXORA';
    Clipboard.setData(ClipboardData(text: text));
    _showSnack('Opportunity copied to clipboard');
  }

  Future<void> _toggleSaved(Opportunity opp, bool wasSaved) async {
    try {
      await widget.repository.toggleSaved(opp.id);
      _showSnack(wasSaved ? 'Removed from saved' : 'Saved');
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not update bookmark.');
    }
  }

  Future<void> _toggleInterest(Opportunity opp, bool wasInterested) async {
    try {
      await widget.repository.toggleInterest(
        currentUserId: widget.currentUserId,
        opportunityId: opp.id,
      );
      _showSnack(wasInterested ? 'Interest withdrawn' : 'Interest noted');
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not update interest.');
    }
  }

  Future<void> _editOpportunity(Opportunity opp) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreateOpportunityScreen(
          authorId: widget.currentUserId,
          authorName: opp.authorName,
          repository: widget.repository,
          existingOpportunity: opp,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Opportunity opp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.palette.bgSurfaceElevated,
        title: const Text('Delete opportunity?'),
        content: const Text(
          'This removes your opportunity from Explore permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.palette.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.deleteOpportunity(
        opp.id,
        currentUserId: widget.currentUserId,
      );
      if (mounted) Navigator.of(context).pop();
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not delete opportunity.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final opp = _liveOpportunity();
    if (opp == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Opportunity')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 36,
                  color: context.palette.textMuted,
                ),
                const SizedBox(height: 12),
                Text(
                  'Opportunity no longer available',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Go Back'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final isNeed = opp.kind == OpportunityKind.need;
    final badgeColor =
        isNeed ? context.palette.secondary : context.palette.primary;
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
            onPressed: () => _toggleSaved(opp, isSaved),
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: isSaved
                  ? context.palette.primary
                  : context.palette.textPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Copy summary',
            onPressed: () => _copySummary(opp),
            icon: const Icon(Icons.share_outlined),
          ),
          if (isMine)
            PopupMenuButton<String>(
              color: context.palette.bgSurfaceElevated,
              onSelected: (value) {
                if (value == 'edit') {
                  _editOpportunity(opp);
                } else if (value == 'delete') {
                  _confirmDelete(opp);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete',
                    style: TextStyle(color: context.palette.error),
                  ),
                ),
              ],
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
                  color: isNeed
                      ? context.palette.accent
                      : badgeColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isNeed ? 'I NEED' : 'I OFFER',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                opp.category,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: context.palette.bgSurface,
              border: Border.all(color: context.palette.borderSubtle),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 5,
                  color: isNeed
                      ? context.palette.secondary
                      : context.palette.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  opp.title,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontFamily: 'NexoraEditorial',
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.18,
                    letterSpacing: -.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            opp.description,
            style: TextStyle(
              color: context.palette.textSecondary,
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
                        color: context.palette.bgSurfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          color: context.palette.textSecondary,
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
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              final callback = widget.onAuthorTap;
              if (callback != null) {
                callback(opp.authorId, opp.authorName);
              } else {
                _showSnack(
                  'Find ${opp.authorName} in Nearby or Network to connect.',
                );
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: context.palette.bgSurfaceElevated,
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: context.palette.textPrimary,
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
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          opp.visibleNearby
                              ? 'Visible to nearby members'
                              : 'Feed only',
                          style: TextStyle(
                            color: context.palette.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.palette.textMuted,
                  ),
                ],
              ),
            ),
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
                        onPressed: () => _toggleInterest(opp, true),
                        child: const Text('Interested · Tap to withdraw'),
                      )
                    : ElevatedButton(
                        onPressed: () => _toggleInterest(opp, false),
                        child: const Text('Express Interest'),
                      ),
              ),
            ),
    );
  }
}
