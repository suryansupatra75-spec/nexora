import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/profile_sections.dart';

/// Screen 11 — Skills & Interests Editor.
/// Uses canonical skill names; never duplicates skill tables.
class SkillsInterestsScreen extends StatefulWidget {
  const SkillsInterestsScreen({
    super.key,
    this.initialOffered = const [],
    this.initialWanted = const [],
    this.initialInterests = const [],
  });

  final List<String> initialOffered;
  final List<String> initialWanted;
  final List<String> initialInterests;

  @override
  State<SkillsInterestsScreen> createState() => _SkillsInterestsScreenState();
}

class _SkillsInterestsScreenState extends State<SkillsInterestsScreen> {
  static const List<String> _skillCatalog = [
    'Flutter',
    'Python',
    'Web Development',
    'UI/UX Design',
    'AI Development',
    'Digital Marketing',
    'Machine Learning',
    'Backend Development',
    'Cybersecurity',
    'App Development',
    'Rust',
    'Supabase',
  ];

  static const List<String> _interestCatalog = [
    'Technology',
    'Startups',
    'Business',
    'Science',
    'Design',
    'Entrepreneurship',
    'Education',
    'AI',
  ];

  final _searchCtrl = TextEditingController();
  late final Set<String> _offered;
  late final Set<String> _wanted;
  late final Set<String> _interests;

  @override
  void initState() {
    super.initState();
    _offered = Set<String>.from(widget.initialOffered);
    _wanted = Set<String>.from(widget.initialWanted);
    _interests = Set<String>.from(widget.initialInterests);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggle(Set<String> target, String value) {
    setState(() {
      if (!target.remove(value)) target.add(value);
    });
  }

  void _save() {
    Navigator.of(context).pop(
      SkillsInterestsResult(
        offeredSkills: _offered.toList(),
        wantedSkills: _wanted.toList(),
        interests: _interests.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredSkills = _skillCatalog
        .where((s) => query.isEmpty || s.toLowerCase().contains(query))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Skills & Interests'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search skills...',
            ),
          ),
          const SizedBox(height: 20),
          const _Header('Skills Offered'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filteredSkills.map((skill) {
              return FilterChip(
                label: Text(skill),
                selected: _offered.contains(skill),
                selectedColor: context.palette.primarySoft,
                checkmarkColor: context.palette.primary,
                onSelected: (_) => _toggle(_offered, skill),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const _Header('Skills Wanted'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filteredSkills.map((skill) {
              return FilterChip(
                label: Text(skill),
                selected: _wanted.contains(skill),
                selectedColor: context.palette.secondarySoft,
                checkmarkColor: context.palette.primary,
                onSelected: (_) => _toggle(_wanted, skill),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const _Header('Interests'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _interestCatalog.map((item) {
              return FilterChip(
                label: Text(item),
                selected: _interests.contains(item),
                selectedColor: context.palette.accent.withOpacity(0.55),
                checkmarkColor: context.palette.primary,
                onSelected: (_) => _toggle(_interests, item),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: _save, child: const Text('Save Changes')),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.palette.textPrimary,
        fontFamily: 'NexoraEditorial',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
    );
  }
}
