import 'package:flutter/material.dart';

import '../../../core/media/media_picker_service.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../domain/profile_sections.dart';
import '../domain/user_profile.dart';
import 'experience_education_screen.dart';
import 'profile_media_screen.dart';
import 'project_showcase_screen.dart';
import 'skills_interests_screen.dart';
import 'social_links_screen.dart';

/// Screen 08 — Edit Profile: Basic Information (+ entry to Screens 09 & 10).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.profile,
    this.mediaPickerService,
    this.onSectionSaved,
    this.latestProfile,
  });

  final UserProfile profile;
  final ValueChanged<UserProfile>? onSectionSaved;
  final UserProfile Function()? latestProfile;
  final MediaPickerService? mediaPickerService;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const List<String> _statusOptions = [
    '',
    'Student',
    'Professional',
    'Founder',
    'Freelancer',
  ];

  static const List<String> _availabilityOptions = [
    '',
    'Open to connect',
    'Hiring',
    'Looking for co-founder',
    'Mentoring',
    'Just exploring',
  ];

  final _formKey = GlobalKey<FormState>();
  late UserProfile _draft;
  late final TextEditingController _nameController;
  late final TextEditingController _handleController;
  late final TextEditingController _headlineController;
  late final TextEditingController _roleController;
  late final TextEditingController _bioController;
  late final TextEditingController _expSummaryController;
  late final TextEditingController _interestsController;
  late final TextEditingController _goalsController;
  late String _statusLabel;
  late String _availabilityTag;

  @override
  void initState() {
    super.initState();
    _draft = widget.profile;
    _nameController = TextEditingController(text: _draft.displayName);
    _handleController = TextEditingController(text: _draft.handle);
    _headlineController = TextEditingController(text: _draft.headline);
    _roleController = TextEditingController(text: _draft.roleLabel);
    _bioController = TextEditingController(text: _draft.bio);
    _expSummaryController =
        TextEditingController(text: _draft.experienceSummary);
    _interestsController =
        TextEditingController(text: _draft.interests.join(', '));
    _goalsController =
        TextEditingController(text: _draft.networkingGoals.join(', '));
    _statusLabel =
        _statusOptions.contains(_draft.statusLabel) ? _draft.statusLabel : '';
    _availabilityTag = _availabilityOptions.contains(_draft.availabilityTag)
        ? _draft.availabilityTag
        : '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _handleController.dispose();
    _headlineController.dispose();
    _roleController.dispose();
    _bioController.dispose();
    _expSummaryController.dispose();
    _interestsController.dispose();
    _goalsController.dispose();
    super.dispose();
  }

  Future<void> _openPhotos() async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => ProfileMediaScreen(
          profile: _draft,
          mediaPickerService: widget.mediaPickerService,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _draft = updated);
    }
  }

  void _commitSection(UserProfile Function(UserProfile) change) {
    setState(() => _draft = change(_draft));
    widget.onSectionSaved?.call(change(widget.latestProfile?.call() ?? _draft));
  }

  Future<void> _openSocialLinks() async {
    final updatedLinks = await Navigator.of(context).push<List<SocialLink>>(
      MaterialPageRoute<List<SocialLink>>(
        builder: (_) => SocialLinksScreen(initialLinks: _draft.socialLinks),
      ),
    );
    if (updatedLinks != null && mounted) {
      _commitSection((current) => current.copyWith(socialLinks: updatedLinks));
    }
  }

  List<String> _parseUniqueCsv(String raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final item in raw.split(',')) {
      final trimmed = item.trim();
      if (trimmed.isEmpty) continue;
      if (seen.add(trimmed.toLowerCase())) out.add(trimmed);
    }
    return out;
  }

  Future<void> _openSkillsEditor() async {
    final typedInterests = _parseUniqueCsv(_interestsController.text);
    final result = await Navigator.of(context).push<SkillsInterestsResult>(
      MaterialPageRoute<SkillsInterestsResult>(
        builder: (_) => SkillsInterestsScreen(
          initialOffered: _draft.skills,
          initialWanted: _draft.wantedSkills,
          initialInterests: typedInterests,
        ),
      ),
    );
    if (result != null && mounted) {
      _interestsController.text = result.interests.join(', ');
      _commitSection(
        (current) => current.copyWith(
          skills: result.offeredSkills,
          wantedSkills: result.wantedSkills,
          interests: result.interests,
        ),
      );
    }
  }

  Future<void> _openExperience() async {
    final result = await Navigator.of(context).push<ExperienceEducationResult>(
      MaterialPageRoute<ExperienceEducationResult>(
        builder: (_) => ExperienceEducationScreen(
          initialExperiences: _draft.experiences,
          initialEducation: _draft.education,
        ),
      ),
    );
    if (result != null && mounted) {
      _commitSection(
        (current) => current.copyWith(
          experiences: result.experiences,
          education: result.education,
        ),
      );
    }
  }

  Future<void> _openProjects() async {
    final result = await Navigator.of(context).push<List<ProjectEntry>>(
      MaterialPageRoute<List<ProjectEntry>>(
        builder: (_) => ProjectShowcaseScreen(
          initialProjects: _draft.projects,
        ),
      ),
    );
    if (result != null && mounted) {
      _commitSection((current) => current.copyWith(projects: result));
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsedInterests = _parseUniqueCsv(_interestsController.text);
    final parsedGoals = _parseUniqueCsv(_goalsController.text);
    final normalizedHandle = _handleController.text
        .trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .toLowerCase();

    Navigator.of(context).pop(
      _draft.copyWith(
        displayName: _nameController.text.trim(),
        handle: normalizedHandle,
        availabilityTag: _availabilityTag,
        headline: _headlineController.text.trim(),
        roleLabel: _roleController.text.trim(),
        statusLabel: _statusLabel,
        bio: _bioController.text.trim(),
        experienceSummary: _expSummaryController.text.trim(),
        interests: parsedInterests,
        networkingGoals: parsedGoals,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Profile sections',
                  style: TextStyle(
                    fontFamily: 'NexoraEditorial',
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: NexoraColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: NexoraColors.primarySoft,
                          child: Icon(
                            Icons.photo_library_outlined,
                            color: NexoraColors.primary,
                            size: 21,
                          ),
                        ),
                        title: const Text('Photos & Cover Image'),
                        subtitle: Text(
                          '${_draft.galleryPaths.length} gallery photo(s)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openPhotos,
                      ),
                      const Divider(),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: NexoraColors.primarySoft,
                          child: Icon(
                            Icons.link_rounded,
                            color: NexoraColors.primary,
                            size: 21,
                          ),
                        ),
                        title: const Text('Social Links'),
                        subtitle: Text(
                          '${_draft.socialLinks.length} link(s) configured',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openSocialLinks,
                      ),
                      const Divider(),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: NexoraColors.primarySoft,
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            color: NexoraColors.primary,
                            size: 21,
                          ),
                        ),
                        title: const Text('Skills & Interests'),
                        subtitle: Text(
                          '${_draft.skills.length} skill(s) selected',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openSkillsEditor,
                      ),
                      const Divider(),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: NexoraColors.primarySoft,
                          child: Icon(
                            Icons.work_outline_rounded,
                            color: NexoraColors.primary,
                            size: 21,
                          ),
                        ),
                        title: const Text('Experience & Education'),
                        subtitle: Text(
                          '${_draft.experiences.length} role(s)'
                          ' · ${_draft.education.length} school(s)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openExperience,
                      ),
                      const Divider(),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: NexoraColors.primarySoft,
                          child: Icon(
                            Icons.rocket_launch_outlined,
                            color: NexoraColors.primary,
                            size: 21,
                          ),
                        ),
                        title: const Text('Project Showcase'),
                        subtitle: Text(
                          '${_draft.projects.length} project(s)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openProjects,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Basic information',
                  style: TextStyle(
                    fontFamily: 'NexoraEditorial',
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: NexoraColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameController,
                  maxLength: 80,
                  validator: InputValidators.displayName,
                  decoration: const InputDecoration(labelText: 'Display Name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _handleController,
                  maxLength: 33,
                  validator: (value) {
                    final raw =
                        (value ?? '').trim().replaceFirst(RegExp(r'^@+'), '');
                    if (raw.isEmpty) return null;
                    if (!RegExp(r'^[a-zA-Z0-9_]{2,32}$').hasMatch(raw)) {
                      return 'Use 2-32 letters, numbers, or underscores.';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Handle',
                    prefixText: '@',
                    hintText: _draft.effectiveHandle,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _availabilityTag,
                  dropdownColor: NexoraColors.bgSurfaceElevated,
                  decoration: const InputDecoration(labelText: 'Availability'),
                  items: _availabilityOptions
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(item.isEmpty ? 'Not specified' : item),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _availabilityTag = v ?? ''),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _headlineController,
                  maxLength: 120,
                  validator: InputValidators.headline,
                  decoration: const InputDecoration(
                    labelText: 'Headline',
                    hintText: 'e.g., Flutter Developer · Indie Builder',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _roleController,
                  maxLength: 80,
                  validator: InputValidators.roleLabel,
                  decoration: const InputDecoration(
                    labelText: 'Professional Role',
                    hintText: 'e.g., Software Engineer',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _statusLabel,
                  dropdownColor: NexoraColors.bgSurfaceElevated,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: _statusOptions
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(s.isEmpty ? 'Not specified' : s),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _statusLabel = v ?? ''),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _bioController,
                  maxLines: 4,
                  maxLength: 400,
                  validator: InputValidators.bio,
                  decoration: const InputDecoration(
                    labelText: 'Bio',
                    hintText: 'What are you building or looking for?',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _expSummaryController,
                  maxLines: 3,
                  maxLength: 400,
                  validator: InputValidators.experienceSummary,
                  decoration: const InputDecoration(
                    labelText: 'Experience Summary',
                    hintText: 'Brief overview of your work or studies',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _interestsController,
                  decoration: const InputDecoration(
                    labelText: 'Networking Interests (comma-separated)',
                    hintText: 'AI, Flutter, Design Systems, Startups',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _goalsController,
                  validator: (value) {
                    final goals = _parseUniqueCsv(value ?? '');
                    if (goals.length > 8) {
                      return 'Add at most 8 networking goals.';
                    }
                    for (final goal in goals) {
                      if (goal.length > 32) {
                        return 'Each goal must be 32 characters or fewer.';
                      }
                    }
                    return null;
                  },
                  decoration: const InputDecoration(
                    labelText: 'Networking Goals (comma-separated)',
                    hintText: 'Co-founder, Mentorship, Collaborators, Job',
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _save,
                  child: const Text('Save Profile'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
