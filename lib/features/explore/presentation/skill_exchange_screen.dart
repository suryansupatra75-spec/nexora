import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/explore_models.dart';

/// Skill Exchange dashboard matching Stitch (`NEXORA - Skill Exchange`).
class SkillExchangeScreen extends StatefulWidget {
  const SkillExchangeScreen({
    super.key,
    required this.repository,
    this.currentUserId,
    this.onSkillsChanged,
  });

  final ExploreRepository repository;
  final String? currentUserId;
  final void Function(List<String> canTeach, List<String> wantToLearn)?
      onSkillsChanged;

  @override
  State<SkillExchangeScreen> createState() => _SkillExchangeScreenState();
}

class _SkillExchangeScreenState extends State<SkillExchangeScreen> {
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

  void _showSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editSkillsDialog() async {
    final result = await showDialog<({String teach, String learn})>(
      context: context,
      builder: (_) => _EditSkillsDialog(
        initialTeach: widget.repository.myTeachingSkills.join(', '),
        initialLearn: widget.repository.myLearningSkills.join(', '),
      ),
    );
    if (result == null) return;
    try {
      await widget.repository.updateMySkills(
        canTeach: result.teach.split(','),
        wantToLearn: result.learn.split(','),
      );
      widget.onSkillsChanged?.call(
        widget.repository.myTeachingSkills,
        widget.repository.myLearningSkills,
      );
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not update skills.');
    }
  }

  Future<void> _requestSwap(SkillMatch match) async {
    try {
      await widget.repository.requestSkillSwap(match.peer.userId);
      _showSnack('Swap request sent to ${match.peer.displayName}');
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not send swap request.');
    }
  }

  Future<void> _withdrawSwap(SkillMatch match) async {
    try {
      await widget.repository.withdrawSkillSwap(match.peer.userId);
      _showSnack('Swap request cancelled');
    } on ExploreFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not cancel swap request.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final teaching = widget.repository.myTeachingSkills;
    final learning = widget.repository.myLearningSkills;
    final matches = widget.repository.findComplementaryMatches(
      excludeUserId: widget.currentUserId,
    );
    final requested = widget.repository.requestedSwapPeerIds;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Skill Exchange'),
        actions: [
          TextButton(
            onPressed: _editSkillsDialog,
            child: const Text('Edit Skills'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: NexoraColors.primary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Give a skill. Get a skill.',
                        style: TextStyle(
                          fontFamily: 'NexoraPoster',
                          fontSize: 30,
                          color: NexoraColors.bgSurface,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Match what you know with what you want to learn.',
                        style: TextStyle(
                          color: NexoraColors.bgSurface,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: NexoraColors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.swap_horiz_rounded,
                    color: NexoraColors.textPrimary,
                    size: 32,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'My Teaching Skills',
                    style: TextStyle(
                      color: NexoraColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (teaching.isEmpty)
                    const Text(
                      'Add skills you can teach to match with learners.',
                      style: TextStyle(
                        color: NexoraColors.textMuted,
                        fontSize: 12,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: teaching
                          .map(
                            (s) => Chip(
                              label: Text(s),
                              backgroundColor:
                                  NexoraColors.primary.withOpacity(0.1),
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 16),
                  const Text(
                    'Want to Learn',
                    style: TextStyle(
                      color: NexoraColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (learning.isEmpty)
                    const Text(
                      'Add skills you want to learn to discover mentors.',
                      style: TextStyle(
                        color: NexoraColors.textMuted,
                        fontSize: 12,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: learning
                          .map(
                            (s) => Chip(
                              label: Text(s),
                              backgroundColor:
                                  NexoraColors.accent.withOpacity(0.6),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Complementary Matches',
            style: TextStyle(
              color: NexoraColors.textPrimary,
              fontSize: 21,
              fontFamily: 'NexoraEditorial',
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (matches.isEmpty)
            NexoraStateCard(
              icon: Icons.swap_horiz_rounded,
              title: 'No skill matches yet',
              message: 'Add skills you can teach and want to learn to find '
                  'complementary peers.',
              accentColor: NexoraColors.secondary,
              actionLabel: 'Edit Skills',
              onAction: _editSkillsDialog,
            )
          else
            ...matches.map((match) {
              final isRequested = requested.contains(match.peer.userId);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          match.peer.displayName,
                          style: const TextStyle(
                            color: NexoraColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          match.peer.headline,
                          style: const TextStyle(
                            color: NexoraColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (match.theyTeachYou.isNotEmpty)
                          Text(
                            'Teaches you: ${match.theyTeachYou.join(', ')}',
                            style: const TextStyle(
                              color: NexoraColors.primaryHover,
                              fontSize: 12,
                            ),
                          ),
                        if (match.youTeachThem.isNotEmpty)
                          Text(
                            'Learns from you: ${match.youTeachThem.join(', ')}',
                            style: const TextStyle(
                              color: NexoraColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: isRequested
                              ? OutlinedButton(
                                  onPressed: () => _withdrawSwap(match),
                                  child: const Text('Swap Requested · Cancel'),
                                )
                              : ElevatedButton(
                                  onPressed: () => _requestSwap(match),
                                  child: const Text('Request Swap'),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _EditSkillsDialog extends StatefulWidget {
  const _EditSkillsDialog({
    required this.initialTeach,
    required this.initialLearn,
  });

  final String initialTeach;
  final String initialLearn;

  @override
  State<_EditSkillsDialog> createState() => _EditSkillsDialogState();
}

class _EditSkillsDialogState extends State<_EditSkillsDialog> {
  late final TextEditingController _teachCtrl;
  late final TextEditingController _learnCtrl;

  @override
  void initState() {
    super.initState();
    _teachCtrl = TextEditingController(text: widget.initialTeach);
    _learnCtrl = TextEditingController(text: widget.initialLearn);
  }

  @override
  void dispose() {
    _teachCtrl.dispose();
    _learnCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NexoraColors.bgSurfaceElevated,
      title: const Text('Edit My Skills'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _teachCtrl,
            decoration: const InputDecoration(
              labelText: 'Can Teach (comma-separated)',
              hintText: 'Flutter, Design Systems',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _learnCtrl,
            decoration: const InputDecoration(
              labelText: 'Want to Learn (comma-separated)',
              hintText: 'Rust, WebGPU',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(
            (teach: _teachCtrl.text, learn: _learnCtrl.text),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
