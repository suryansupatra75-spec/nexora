import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/user_profile.dart';

int _nextLinkId(Iterable<String> existingIds) {
  var maxNum = 0;
  final pattern = RegExp(r'^link-(\d+)$');
  for (final id in existingIds) {
    final match = pattern.firstMatch(id);
    if (match != null) {
      final parsed = int.tryParse(match.group(1)!) ?? 0;
      if (parsed > maxNum) maxNum = parsed;
    }
  }
  return maxNum + 1;
}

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
    _nextId = _nextLinkId(_links.map((l) => l.id));
  }

  Future<void> _openEditor({SocialLink? existing}) async {
    final nextId = existing?.id ?? 'link-$_nextId';
    final saved = await showDialog<SocialLink>(
      context: context,
      builder: (_) => _SocialLinkDialog(
        id: nextId,
        existing: existing,
        defaultOrder: _links.length,
      ),
    );

    if (saved == null || !mounted) return;
    setState(() {
      if (existing == null) {
        _nextId++;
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
                    'Add GitHub, YouTube, LinkedIn, Instagram, or portfolio '
                    'links with HTTPS validation.',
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
                    leading: CircleAvatar(
                      backgroundColor: link.isVisible
                          ? NexoraColors.primarySoft
                          : NexoraColors.bgSurfaceElevated,
                      child: Icon(
                        link.isVisible
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: link.isVisible
                            ? NexoraColors.primary
                            : NexoraColors.textMuted,
                      ),
                    ),
                    title: Text(
                      link.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: NexoraColors.textPrimary,
                      ),
                    ),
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

class _SocialLinkDialog extends StatefulWidget {
  const _SocialLinkDialog({
    required this.id,
    required this.defaultOrder,
    this.existing,
  });

  final String id;
  final int defaultOrder;
  final SocialLink? existing;

  @override
  State<_SocialLinkDialog> createState() => _SocialLinkDialogState();
}

class _SocialLinkDialogState extends State<_SocialLinkDialog> {
  final _formKey = GlobalKey<FormState>();
  late SocialPlatform _platform;
  late final TextEditingController _labelCtrl;
  late final TextEditingController _urlCtrl;
  late bool _isVisible;

  @override
  void initState() {
    super.initState();
    _platform = widget.existing?.platform ?? SocialPlatform.github;
    _labelCtrl = TextEditingController(text: widget.existing?.label ?? '');
    _urlCtrl = TextEditingController(text: widget.existing?.url ?? '');
    _isVisible = widget.existing?.isVisible ?? true;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      SocialLink(
        id: widget.id,
        platform: _platform,
        label: _labelCtrl.text.trim(),
        url: _urlCtrl.text.trim(),
        isVisible: _isVisible,
        displayOrder: widget.existing?.displayOrder ?? widget.defaultOrder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NexoraColors.bgSurfaceElevated,
      title: Text(widget.existing == null ? 'Add Link' : 'Edit Link'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<SocialPlatform>(
                value: _platform,
                dropdownColor: NexoraColors.bgSurfaceElevated,
                decoration: const InputDecoration(labelText: 'Platform'),
                items: SocialPlatform.values
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(p.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _platform = v);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _labelCtrl,
                validator: InputValidators.socialLabel,
                decoration: const InputDecoration(
                  labelText: 'Display Label',
                  hintText: 'e.g., My Projects',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                validator: (v) => InputValidators.httpsUrl(v, required: true),
                decoration: const InputDecoration(
                  labelText: 'HTTPS URL',
                  hintText: 'https://github.com/username',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isVisible,
                onChanged: (v) => setState(() => _isVisible = v),
                title: const Text('Visible on public profile'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
