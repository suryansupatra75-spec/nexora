import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/profile_sections.dart';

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
    _nextId = _projects.length + 1;
  }

  Future<void> _addProject() async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final techCtrl = TextEditingController();
    final roleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final repoCtrl = TextEditingController();
    var isPublic = true;

    final saved = await showDialog<ProjectEntry>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              backgroundColor: NexoraColors.bgSurfaceElevated,
              title: const Text('Add Project'),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: titleCtrl,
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
                        controller: descCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: roleCtrl,
                        decoration: const InputDecoration(labelText: 'Role'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: techCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Technologies (comma-separated)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: urlCtrl,
                        validator: (v) =>
                            InputValidators.httpsUrl(v, required: false),
                        decoration: const InputDecoration(
                          labelText: 'Project URL (optional https://)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: repoCtrl,
                        validator: (v) =>
                            InputValidators.httpsUrl(v, required: false),
                        decoration: const InputDecoration(
                          labelText: 'GitHub Repo (optional https://)',
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: isPublic,
                        onChanged: (v) => setDialog(() => isPublic = v),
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
                    final techs = techCtrl.text
                        .split(',')
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList();
                    Navigator.of(dialogContext).pop(
                      ProjectEntry(
                        id: 'proj-${_nextId++}',
                        title: titleCtrl.text.trim(),
                        description: descCtrl.text.trim(),
                        roleLabel: roleCtrl.text.trim(),
                        technologies: techs,
                        projectUrl: urlCtrl.text.trim(),
                        repoUrl: repoCtrl.text.trim(),
                        isPublic: isPublic,
                      ),
                    );
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    descCtrl.dispose();
    techCtrl.dispose();
    roleCtrl.dispose();
    urlCtrl.dispose();
    repoCtrl.dispose();

    if (saved != null && mounted) {
      setState(() => _projects.add(saved));
    }
  }

  void _save() {
    Navigator.of(context).pop(List<ProjectEntry>.from(_projects));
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
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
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
                        if (p.description.isNotEmpty)
                          Text(
                            p.description,
                            style: const TextStyle(
                              color: NexoraColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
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
