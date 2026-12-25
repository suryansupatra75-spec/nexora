import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/profile_sections.dart';

/// Screen 12 — Experience & Education Timeline Editor.
class ExperienceEducationScreen extends StatefulWidget {
  const ExperienceEducationScreen({
    super.key,
    this.initialExperiences = const [],
    this.initialEducation = const [],
  });

  final List<ExperienceEntry> initialExperiences;
  final List<EducationEntry> initialEducation;

  @override
  State<ExperienceEducationScreen> createState() =>
      _ExperienceEducationScreenState();
}

class _ExperienceEducationScreenState extends State<ExperienceEducationScreen> {
  late List<ExperienceEntry> _experiences;
  late List<EducationEntry> _education;
  int _nextId = 1;

  @override
  void initState() {
    super.initState();
    _experiences = List<ExperienceEntry>.from(widget.initialExperiences);
    _education = List<EducationEntry>.from(widget.initialEducation);
    _nextId = _experiences.length + _education.length + 1;
  }

  Future<void> _addExperience() async {
    final titleCtrl = TextEditingController();
    final orgCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final startCtrl = TextEditingController();
    final endCtrl = TextEditingController();
    var isCurrent = false;

    final saved = await showDialog<ExperienceEntry>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              backgroundColor: NexoraColors.bgSurfaceElevated,
              title: const Text('Add Experience'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: orgCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Organization',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: startCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Start (e.g., 2024)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (!isCurrent)
                      TextField(
                        controller: endCtrl,
                        decoration: const InputDecoration(
                          labelText: 'End (e.g., 2026)',
                        ),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: isCurrent,
                      onChanged: (v) => setDialog(() => isCurrent = v),
                      title: const Text('Currently working here'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    final org = orgCtrl.text.trim();
                    if (title.isEmpty || org.isEmpty) return;
                    Navigator.of(dialogContext).pop(
                      ExperienceEntry(
                        id: 'exp-${_nextId++}',
                        title: title,
                        organization: org,
                        description: descCtrl.text.trim(),
                        startDate: startCtrl.text.trim(),
                        endDate: isCurrent ? '' : endCtrl.text.trim(),
                        isCurrent: isCurrent,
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
    orgCtrl.dispose();
    descCtrl.dispose();
    startCtrl.dispose();
    endCtrl.dispose();

    if (saved != null && mounted) {
      setState(() => _experiences.add(saved));
    }
  }

  Future<void> _addEducation() async {
    final instCtrl = TextEditingController();
    final progCtrl = TextEditingController();
    final startCtrl = TextEditingController();
    final endCtrl = TextEditingController();

    final saved = await showDialog<EducationEntry>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: NexoraColors.bgSurfaceElevated,
          title: const Text('Add Education'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: instCtrl,
                  decoration: const InputDecoration(labelText: 'Institution'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: progCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Course / Program',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: startCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Start Year'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: endCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'End Year'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final inst = instCtrl.text.trim();
                if (inst.isEmpty) return;
                Navigator.of(dialogContext).pop(
                  EducationEntry(
                    id: 'edu-${_nextId++}',
                    institution: inst,
                    program: progCtrl.text.trim(),
                    startYear: startCtrl.text.trim(),
                    endYear: endCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    instCtrl.dispose();
    progCtrl.dispose();
    startCtrl.dispose();
    endCtrl.dispose();

    if (saved != null && mounted) {
      setState(() => _education.add(saved));
    }
  }

  void _save() {
    Navigator.of(context).pop(
      ExperienceEducationResult(
        experiences: List<ExperienceEntry>.from(_experiences),
        education: List<EducationEntry>.from(_education),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Experience & Education'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Done')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Experience',
                  style: TextStyle(
                    color: NexoraColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _addExperience,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_experiences.isEmpty)
            const NexoraStateCard(
              icon: Icons.work_outline_rounded,
              title: 'No experience entries yet',
              message: 'Add internships, jobs, or builder roles.',
            )
          else
            ..._experiences.asMap().entries.map((entry) {
              final e = entry.value;
              final period = e.isCurrent
                  ? '${e.startDate} – Present'
                  : '${e.startDate} – ${e.endDate}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    title: Text(e.title),
                    subtitle: Text('${e.organization} · $period'),
                    trailing: IconButton(
                      onPressed: () {
                        setState(() => _experiences.removeAt(entry.key));
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: NexoraColors.error,
                      ),
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Education',
                  style: TextStyle(
                    color: NexoraColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _addEducation,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_education.isEmpty)
            const NexoraStateCard(
              icon: Icons.school_outlined,
              title: 'No education entries yet',
              message: 'Add your university, degree, or bootcamp.',
              accentColor: NexoraColors.secondary,
            )
          else
            ..._education.asMap().entries.map((entry) {
              final ed = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    title: Text(ed.institution),
                    subtitle: Text(
                      '${ed.program} · ${ed.startYear} – ${ed.endYear}',
                    ),
                    trailing: IconButton(
                      onPressed: () {
                        setState(() => _education.removeAt(entry.key));
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: NexoraColors.error,
                      ),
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
