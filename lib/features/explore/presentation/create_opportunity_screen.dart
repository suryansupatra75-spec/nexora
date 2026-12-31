import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../domain/explore_models.dart';

/// Create or edit an opportunity post with client-side validation.
class CreateOpportunityScreen extends StatefulWidget {
  const CreateOpportunityScreen({
    super.key,
    required this.authorId,
    required this.authorName,
    required this.repository,
    this.existingOpportunity,
  });

  final String authorId;
  final String authorName;
  final ExploreRepository repository;
  final Opportunity? existingOpportunity;

  @override
  State<CreateOpportunityScreen> createState() =>
      _CreateOpportunityScreenState();
}

class _CreateOpportunityScreenState extends State<CreateOpportunityScreen> {
  static const List<String> _baseCategories = [
    'Tech',
    'Design',
    'Startups',
    'AI',
    'Study',
    'Freelance',
    'Collaboration',
  ];

  late final List<String> _categories;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _tagsController;

  late OpportunityKind _kind;
  late String _category;
  late bool _visibleNearby;
  bool _submitting = false;
  String? _error;

  bool get _isEditing => widget.existingOpportunity != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingOpportunity;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _tagsController = TextEditingController(
      text: existing?.tags.join(', ') ?? '',
    );
    _kind = existing?.kind ?? OpportunityKind.need;
    final rawCat = (existing?.category ?? '').trim();
    _categories = List<String>.from(_baseCategories);
    if (rawCat.isNotEmpty && !_categories.contains(rawCat)) {
      _categories.add(rawCat);
    }
    _category = rawCat.isNotEmpty ? rawCat : _categories.first;
    _visibleNearby = existing?.visibleNearby ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  List<String> _parsedTags(String raw) {
    final seen = <String>{};
    final result = <String>[];
    for (final part in raw.split(',')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      if (seen.add(trimmed.toLowerCase())) result.add(trimmed);
    }
    return result;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final tags = _parsedTags(_tagsController.text);
      final existing = widget.existingOpportunity;
      if (existing != null) {
        await widget.repository.updateOpportunity(
          opportunityId: existing.id,
          currentUserId: widget.authorId,
          kind: _kind,
          category: _category,
          title: _titleController.text,
          description: _descriptionController.text,
          tags: tags,
          visibleNearby: _visibleNearby,
        );
      } else {
        await widget.repository.createOpportunity(
          authorId: widget.authorId,
          authorName: widget.authorName,
          kind: _kind,
          category: _category,
          title: _titleController.text,
          description: _descriptionController.text,
          tags: tags,
          visibleNearby: _visibleNearby,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ExploreFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to save opportunity. Try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Opportunity' : 'Create Opportunity'),
        actions: [
          TextButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_isEditing ? 'Save' : 'Post'),
          ),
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
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.palette.accent,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: context.palette.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_note_rounded,
                        color: context.palette.textPrimary,
                        size: 38,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEditing
                                  ? 'Refine your post'
                                  : 'Put your idea out there',
                              style: TextStyle(
                                fontFamily: 'NexoraPoster',
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                color: context.palette.textPrimary,
                                height: 1.06,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Explain what you need or can offer.',
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('I NEED')),
                        selected: _kind == OpportunityKind.need,
                        selectedColor: context.palette.accent,
                        onSelected: (_) {
                          setState(() => _kind = OpportunityKind.need);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('I OFFER')),
                        selected: _kind == OpportunityKind.offer,
                        selectedColor:
                            context.palette.primary.withOpacity(0.24),
                        onSelected: (_) {
                          setState(() => _kind = OpportunityKind.offer);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g., Looking for Flutter co-builder',
                  ),
                  validator: (value) {
                    final len = value?.trim().length ?? 0;
                    if (len < 3) return 'Enter at least 3 characters.';
                    if (len > 120) return 'Keep title under 120 characters.';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText:
                        'Share context, timeline, and ideal collaborator.',
                  ),
                  validator: (value) {
                    final len = value?.trim().length ?? 0;
                    if (len < 10) return 'Enter at least 10 characters.';
                    if (len > 2000) return 'Keep description under 2000 chars.';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _category,
                  dropdownColor: context.palette.bgSurfaceElevated,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: _categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _tagsController,
                  decoration: const InputDecoration(
                    labelText: 'Skill Tags (comma-separated)',
                    hintText: 'Flutter, Supabase, UI/UX',
                    helperText: 'Up to 8 tags, max 24 characters each',
                  ),
                  validator: (value) {
                    final tags = _parsedTags(value ?? '');
                    if (tags.length > 8) return 'Add at most 8 tags.';
                    for (final tag in tags) {
                      if (tag.length > 24) {
                        return 'Keep each tag under 24 characters.';
                      }
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _visibleNearby,
                  onChanged: (v) => setState(() => _visibleNearby = v),
                  title: const Text('Visible to nearby matches'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(color: context.palette.error),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.palette.bgSurface,
                          ),
                        )
                      : Text(
                          _isEditing ? 'Save Changes' : 'Publish Opportunity',
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
