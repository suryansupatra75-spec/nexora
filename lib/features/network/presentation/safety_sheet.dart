import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/network_models.dart';

/// Shared bottom sheet for blocking or reporting a member.
Future<void> showSafetyActionSheet({
  required BuildContext context,
  required ConnectionMember member,
  required NetworkRepository repository,
}) async {
  await showModalBottomSheet<void>(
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
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await repository.reportUser(
                    memberId: member.id,
                    reason: 'Inappropriate behavior',
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Report submitted for review.'),
                      ),
                    );
                  }
                },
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
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await repository.blockUser(member.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Blocked ${member.displayName}.'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
