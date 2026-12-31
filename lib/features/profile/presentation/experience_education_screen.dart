import 'package:flutter/material.dart';

import '../../../core/supabase/profile_portfolio.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/state_cards.dart';
import '../domain/profile_sections.dart';

String? _dateError(String? value, [String? start]) {
  try {
    final date = profileDate(value ?? '');
    final from = profileDate(start ?? '');
    if (date != null && from != null && date.compareTo(from) < 0) {
      return 'End must follow start.';
    }
    return null;
  } on FormatException {
    return 'Use YYYY, YYYY-MM or YYYY-MM-DD.';
  }
}

String? _yearError(String? value, [String? start]) {
  if (value == null || value.trim().isEmpty) return null;
  final year = int.tryParse(value.trim());
  if (year == null || year < 1950 || year > 2100) return 'Use 1950 to 2100.';
  if (year < (int.tryParse(start?.trim() ?? '') ?? 1950)) return 'Check end year.';
  return null;
}

int _nextNumericId(Iterable<String> existingIds, String prefix) {
  var maxNum = 0;
  final pattern = RegExp('^${RegExp.escape(prefix)}(\\d+)\$');
  for (final id in existingIds) {
    final match = pattern.firstMatch(id);
    if (match != null) {
      final parsed = int.tryParse(match.group(1)!) ?? 0;
      if (parsed > maxNum) maxNum = parsed;
    }
  }
  return maxNum + 1;
}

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
  int _nextExpId = 1;
  int _nextEduId = 1;

  @override
  void initState() {
    super.initState();
    _experiences = List<ExperienceEntry>.from(widget.initialExperiences);
    _education = List<EducationEntry>.from(widget.initialEducation);
    _nextExpId = _nextNumericId(_experiences.map((e) => e.id), 'exp-');
    _nextEduId = _nextNumericId(_education.map((e) => e.id), 'edu-');
  }

  Future<void> _addExperience() async {
    final saved = await showDialog<ExperienceEntry>(
      context: context,
      builder: (_) => _AddExperienceDialog(id: 'exp-$_nextExpId'),
    );
    if (saved != null && mounted) {
      setState(() {
        _nextExpId++;
        _experiences.add(saved);
      });
    }
  }

  Future<void> _addEducation() async {
    final saved = await showDialog<EducationEntry>(
      context: context,
      builder: (_) => _AddEducationDialog(id: 'edu-$_nextEduId'),
    );
    if (saved != null && mounted) {
      setState(() {
        _nextEduId++;
        _education.add(saved);
      });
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
                    fontFamily: 'NexoraEditorial',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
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
              final period = formatDateRange(
                e.startDate,
                e.endDate,
                isCurrent: e.isCurrent,
              );
              final subtitle = <String>[
                if (e.organization.trim().isNotEmpty) e.organization.trim(),
                if (period.isNotEmpty) period,
              ].join(' · ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    title: Text(e.title),
                    subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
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
                    fontFamily: 'NexoraEditorial',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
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
              final years = formatDateRange(ed.startYear, ed.endYear);
              final subtitle = <String>[
                if (ed.program.trim().isNotEmpty) ed.program.trim(),
                if (years.isNotEmpty) years,
              ].join(' · ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    title: Text(ed.institution),
                    subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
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

class _AddExperienceDialog extends StatefulWidget {
  const _AddExperienceDialog({required this.id});

  final String id;

  @override
  State<_AddExperienceDialog> createState() => _AddExperienceDialogState();
}

class _AddExperienceDialogState extends State<_AddExperienceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _orgCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  bool _isCurrent = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _orgCtrl.dispose();
    _descCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      ExperienceEntry(
        id: widget.id,
        title: _titleCtrl.text.trim(),
        organization: _orgCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        startDate: _startCtrl.text.trim(),
        endDate: _isCurrent ? '' : _endCtrl.text.trim(),
        isCurrent: _isCurrent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NexoraColors.bgSurfaceElevated,
      title: const Text('Add Experience'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleCtrl,
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Title is required.' : null,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _orgCtrl,
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Organization is required.'
                    : null,
                decoration: const InputDecoration(labelText: 'Organization'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _startCtrl,
                validator: (value) => _dateError(value),
                decoration: const InputDecoration(
                  labelText: 'Start (e.g., 2024)',
                ),
              ),
              const SizedBox(height: 10),
              if (!_isCurrent)
                TextFormField(
                  controller: _endCtrl,
                validator: (value) => _dateError(value, _startCtrl.text),
                  decoration: const InputDecoration(
                    labelText: 'End (e.g., 2026)',
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isCurrent,
                onChanged: (v) => setState(() => _isCurrent = v),
                title: const Text('Currently working here'),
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

class _AddEducationDialog extends StatefulWidget {
  const _AddEducationDialog({required this.id});

  final String id;

  @override
  State<_AddEducationDialog> createState() => _AddEducationDialogState();
}

class _AddEducationDialogState extends State<_AddEducationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _instCtrl = TextEditingController();
  final _progCtrl = TextEditingController();
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();

  @override
  void dispose() {
    _instCtrl.dispose();
    _progCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      EducationEntry(
        id: widget.id,
        institution: _instCtrl.text.trim(),
        program: _progCtrl.text.trim(),
        startYear: _startCtrl.text.trim(),
        endYear: _endCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NexoraColors.bgSurfaceElevated,
      title: const Text('Add Education'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _instCtrl,
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Institution is required.'
                    : null,
                decoration: const InputDecoration(labelText: 'Institution'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _progCtrl,
                decoration: const InputDecoration(
                  labelText: 'Course / Program',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _startCtrl,
                validator: (value) => _yearError(value),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Start Year'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _endCtrl,
                validator: (value) => _yearError(value, _startCtrl.text),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'End Year'),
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
