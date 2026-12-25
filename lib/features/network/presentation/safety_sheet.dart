import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/network_models.dart';

const List<String> _reportReasons = [
  'Spam',
  'Harassment',
  'Impersonation',
  'Inappropriate behavior',
  'Other',
];

/// Shared bottom sheet for blocking or reporting a member.
/// Returns `true` if the user was blocked so callers can pop safely.
Future<bool> showSafetyActionSheet({
  required BuildContext context,
  required ConnectionMember member,
  required NetworkRepository repository,
}) async {
  final result = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: NexoraColors.bgSurfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                member.displayName,
                style: const TextStyle(
                  color: NexoraColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: NexoraColors.warning,
                ),
                title: const Text('Report User'),
                onTap: () => Navigator.of(sheetContext).pop('report'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.block_rounded,
                  color: NexoraColors.error,
                ),
                title: const Text(
                  'Block User',
                  style: TextStyle(color: NexoraColors.error),
                ),
                onTap: () => Navigator.of(sheetContext).pop('block'),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (result == 'block') {
    try {
      await repository.blockUser(member.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Blocked ${member.displayName}.')),
        );
      }
      return true;
    } on NetworkFailure catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not block user right now.')),
        );
      }
      return false;
    }
  }

  if (result == 'report' && context.mounted) {
    final submitted = await _showReportDialog(
      context: context,
      member: member,
      repository: repository,
    );
    if (submitted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report submitted for review.')),
      );
    }
  }

  return false;
}

Future<bool> _showReportDialog({
  required BuildContext context,
  required ConnectionMember member,
  required NetworkRepository repository,
}) async {
  var selectedReason = _reportReasons.first;
  final detailsController = TextEditingController();
  try {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: NexoraColors.bgSurfaceElevated,
              title: Text('Report ${member.displayName}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _reportReasons.map((reason) {
                        final selected = selectedReason == reason;
                        return ChoiceChip(
                          label: Text(reason),
                          selected: selected,
                          onSelected: (_) {
                            setDialogState(() => selectedReason = reason);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: detailsController,
                      maxLines: 3,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        hintText: 'Additional details (optional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Submit Report'),
                ),
              ],
            );
          },
        );
      },
    );
    if (confirmed != true) return false;
    try {
      await repository.reportUser(
        memberId: member.id,
        reason: selectedReason,
        details: detailsController.text.trim(),
      );
      return true;
    } on NetworkFailure catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not submit report right now.')),
        );
      }
      return false;
    }
  } finally {
    detailsController.dispose();
  }
}
