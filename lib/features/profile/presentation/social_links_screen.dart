import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/user_profile.dart';

/// Screen 10 — Social Links Manager.
/// Strict HTTPS-only URL validation + per-link visibility toggles.
class SocialLinksScreen extends StatefulWidget {
  const SocialLinksScreen({super.key, required this.initialLinks});

  final List<SocialLink> initialLinks;

  @override
  State<SocialLinksScreen> createState() => _SocialLinksScreenState();
}

class _SocialLinksScreenState extends State<SocialLinksScreen> {
  late List<SocialLink> _links;
  int _nextId = 1;

  @override
  void initState() {
    super.initState();
    _links = List<SocialLink>.from(widget.initialLinks);
    _nextId = _links.length + 1;
  }

  Future<void> _openEditor({SocialLink? existing}) async {
    final formKey = GlobalKey<FormState>();
    var platform = existing?.platform ?? SocialPlatform.github;
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    var isVisible = existing?.isVisible ?? true;

    final saved = await showDialog<SocialLink>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: NexoraColors.bgSurfaceElevated,
              title: Text(existing == null ? 'Add Link' : 'Edit Link'),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<SocialPlatform>(
                        value: platform,
                        dropdownColor: NexoraColors.bgSurfaceElevated,
                        decoration:
                            const InputDecoration(labelText: 'Platform'),
                        items: SocialPlatform.values
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => platform = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: labelCtrl,
                        validator: InputValidators.socialLabel,
                        decoration: const InputDecoration(
                          labelText: 'Display Label',
                          hintText: 'e.g., My Projects',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: urlCtrl,
                        keyboardType: TextInputType.url,
                        validator: (v) =>
                            InputValidators.httpsUrl(v, required: true),
                        decoration: const InputDecoration(
                          labelText: 'HTTPS URL',
                          hintText: 'https://github.com/username',
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: isVisible,
                        onChanged: (v) => setDialogState(() => isVisible = v),
                        title: const Text('Visible on public profile'),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    Navigator.of(dialogContext).pop(
                      SocialLink(
                        id: existing?.id ?? 'link-${_nextId++}',
                        platform: platform,
                        label: labelCtrl.text.trim(),
                        url: urlCtrl.text.trim(),
                        isVisible: isVisible,
                        displayOrder: existing?.displayOrder ?? _links.length,
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    labelCtrl.dispose();
    urlCtrl.dispose();

    if (saved == null || !mounted) return;
    setState(() {
      if (existing == null) {
        _links.add(saved);
      } else {
        final idx = _links.indexWhere((l) => l.id == existing.id);
        if (idx != -1) _links[idx] = saved;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Social Links'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(_links),
            child: const Text('Done'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Link'),
      ),
      body: _links.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: NexoraStateCard(
                icon: Icons.link_rounded,
                title: 'No social links yet',
                message:
                    'Add GitHub, YouTube, LinkedIn, Instagram, or portfolio links with HTTPS validation.',
                actionLabel: 'Add Link',
                onAction: () => _openEditor(),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: _links.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final link = _links[index];
                return Card(
                  child: ListTile(
                    leading: Icon(
                      link.isVisible
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: link.isVisible
                          ? NexoraColors.primary
                          : NexoraColors.textMuted,
                    ),
                    title: Text(link.label),
                    subtitle: Text(
                      '${link.platform.label} · ${link.url}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit link',
                          onPressed: () => _openEditor(existing: link),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete link',
                          onPressed: () {
                            setState(() => _links.removeAt(index));
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: NexoraColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
