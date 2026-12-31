import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/profile_sections.dart';

int _nextProjectId(Iterable<String> existingIds) {
  var maxNum = 0;
  final pattern = RegExp(r'^proj-(\d+)$');
  for (final id in existingIds) {
    final match = pattern.firstMatch(id);
    if (match != null) {
      final parsed = int.tryParse(match.group(1)!) ?? 0;
      if (parsed > maxNum) maxNum = parsed;
    }
  }
  return maxNum + 1;
}

/// Screen 13 — Project Showcase Manager.
/// Strict HTTPS validation on external/repo URLs & public visibility toggle.
class ProjectShowcaseScreen extends StatefulWidget {
  const ProjectShowcaseScreen({super.key, this.initialProjects = const []});

  final List<ProjectEntry> initialProjects;

  @override
  State<ProjectShowcaseScreen> createState() => _ProjectShowcaseScreenState();
}

class _ProjectShowcaseScreenState extends State<ProjectShowcaseScreen> {
  late List<ProjectEntry> _projects;
  int _nextId = 1;

  @override
  void initState() {
    super.initState();
    _projects = List<ProjectEntry>.from(widget.initialProjects);
    _nextId = _nextProjectId(_projects.map((p) => p.id));
  }

  Future<void> _addProject() async {
    final saved = await showDialog<ProjectEntry>(
      context: context,
      builder: (_) => _AddProjectDialog(id: 'proj-$_nextId'),
    );
    if (saved != null && mounted) {
      setState(() {
        _nextId++;
        _projects.add(saved);
      });
    }
  }

  void _save() {
    Navigator.of(context).pop(List<ProjectEntry>.from(_projects));
  }

  Future<void> _copyUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Project Showcase'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Done')),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addProject,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Project'),
      ),
      body: _projects.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: NexoraStateCard(
                icon: Icons.rocket_launch_outlined,
                title: 'No projects showcased yet',
                message:
                    'Add builds, apps, or research with validated HTTPS links.',
                actionLabel: 'Add Project',
                onAction: _addProject,
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: _projects.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final p = _projects[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.title,
                                style: const TextStyle(
                                  color: NexoraColors.textPrimary,
                                  fontFamily: 'NexoraEditorial',
                                  fontSize: 23,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              p.isPublic
                                  ? Icons.public_rounded
                                  : Icons.lock_outline_rounded,
                              size: 16,
                              color: p.isPublic
                                  ? NexoraColors.primary
                                  : NexoraColors.textMuted,
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() => _projects.removeAt(index));
                              },
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: NexoraColors.error,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        if (p.roleLabel.isNotEmpty) ...[
                          Text(
                            p.roleLabel,
                            style: const TextStyle(
                              color: NexoraColors.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (p.description.isNotEmpty)
                          Text(
                            p.description,
                            style: const TextStyle(
                              color: NexoraColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        if (p.projectUrl.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: () => _copyUrl(p.projectUrl),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    p.projectUrl,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: NexoraColors.primary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color: NexoraColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (p.repoUrl.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: () => _copyUrl(p.repoUrl),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    p.repoUrl,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: NexoraColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color: NexoraColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (p.technologies.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: p.technologies
                                .map(
                                  (t) => Chip(
                                    label: Text(
                                      t,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _AddProjectDialog extends StatefulWidget {
  const _AddProjectDialog({required this.id});

  final String id;

  @override
  State<_AddProjectDialog> createState() => _AddProjectDialogState();
}

class _AddProjectDialogState extends State<_AddProjectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _techCtrl = TextEditingController();
  final _roleCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _repoCtrl = TextEditingController();
  bool _isPublic = true;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _techCtrl.dispose();
    _roleCtrl.dispose();
    _urlCtrl.dispose();
    _repoCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final techs = _techCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    Navigator.of(context).pop(
      ProjectEntry(
        id: widget.id,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        roleLabel: _roleCtrl.text.trim(),
        technologies: techs,
        projectUrl: _urlCtrl.text.trim(),
        repoUrl: _repoCtrl.text.trim(),
        isPublic: _isPublic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NexoraColors.bgSurfaceElevated,
      title: const Text('Add Project'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleCtrl,
                validator: (v) {
                  final len = v?.trim().length ?? 0;
                  if (len == 0) return 'Title is required.';
                  if (len > 100) return 'Max 100 characters.';
                  return null;
                },
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _roleCtrl,
                decoration: const InputDecoration(labelText: 'Role'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _techCtrl,
                decoration: const InputDecoration(
                  labelText: 'Technologies (comma-separated)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _urlCtrl,
                validator: (v) => InputValidators.httpsUrl(v, required: false),
                decoration: const InputDecoration(
                  labelText: 'Project URL (optional https://)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _repoCtrl,
                validator: (v) => InputValidators.httpsUrl(v, required: false),
                decoration: const InputDecoration(
                  labelText: 'GitHub Repo (optional https://)',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isPublic,
                onChanged: (v) => setState(() => _isPublic = v),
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
          child: const Text('Add'),
        ),
      ],
    );
  }
}
