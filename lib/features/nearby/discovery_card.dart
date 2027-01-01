import 'package:flutter/material.dart';
import '../profile/domain/user_profile.dart';

/// Cards only change the Bluetooth introduction. Profile privacy still applies.
enum CardKind { standard, professional, social, student, business, custom }

class DiscoveryCard {
  const DiscoveryCard({
    this.kind = CardKind.standard,
    this.custom = '',
    this.fields = const {'Skills'},
  });
  final CardKind kind;
  final String custom;
  final Set<String> fields;
  String get label => kind == CardKind.standard
      ? 'My profile'
      : kind.name[0].toUpperCase() + kind.name.substring(1);
  Map<String, dynamic> toJson() =>
      {'kind': kind.name, 'custom': custom, 'fields': fields.toList()};
  factory DiscoveryCard.restore(Object? value) {
    if (value is! Map) return const DiscoveryCard();
    return DiscoveryCard(
      kind: CardKind.values.firstWhere(
        (e) => e.name == value['kind'],
        orElse: () => CardKind.standard,
      ),
      custom: value['custom'] is String ? value['custom'] as String : '',
      fields: value['fields'] is List
          ? (value['fields'] as List).whereType<String>().toSet()
          : const {'Skills'},
    );
  }
  Map<String, Object?> preview(UserProfile p) {
    if (!p.isPublic) return {};
    final data = p.toBlePreview();
    if (kind == CardKind.standard) return data;
    final include = switch (kind) {
      CardKind.professional => {'Skills', 'Bio'},
      CardKind.social => {'Interests', 'Bio'},
      CardKind.student => {'Skills', 'Interests'},
      CardKind.business => {'Skills', 'Bio'},
      _ => fields,
    };
    final heading = switch (kind) {
      CardKind.custom => custom,
      CardKind.social => p.interests.take(3).join(' · '),
      CardKind.student when p.showExperience && p.education.isNotEmpty =>
        p.education.first.program,
      CardKind.professional when p.showExperience && p.experiences.isNotEmpty =>
        p.experiences.first.title,
      CardKind.business when p.publicProjects.isNotEmpty =>
        p.publicProjects.first.title,
      _ => p.headline,
    };
    return {
      'displayName': data['displayName'],
      'handle': data['handle'],
      'roleLabel': '$label card',
      'headline': heading,
      if (include.contains('Bio') && p.showBio) 'bio': data['bio'],
      if (include.contains('Skills')) 'skills': data['skills'],
      if (include.contains('Interests')) 'interests': data['interests'],
    };
  }
}

class CardEditor extends StatefulWidget {
  const CardEditor({required this.profile, required this.card, super.key});
  final UserProfile profile;
  final DiscoveryCard card;
  @override
  State<CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<CardEditor> {
  late CardKind kind = widget.card.kind;
  late final fields = {...widget.card.fields};
  late String custom = widget.card.custom;
  @override
  Widget build(BuildContext context) {
    final card =
        DiscoveryCard(kind: kind, custom: custom.trim(), fields: fields);
    final data = card.preview(widget.profile);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile identities')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Choose your Bluetooth introduction. Your name, handle and photo stay the same. Your online profile and connections keep their existing visibility.',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (final item in CardKind.values)
                ChoiceChip(
                  label: Text(DiscoveryCard(kind: item).label),
                  selected: kind == item,
                  onSelected: (_) => setState(() => kind = item),
                ),
            ],
          ),
          if (kind == CardKind.custom) ...[
            TextFormField(
              initialValue: custom,
              maxLength: 70,
              decoration: const InputDecoration(labelText: 'Custom headline'),
              onChanged: (v) => setState(() => custom = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final field in [
                  'Skills',
                  'Interests',
                  if (widget.profile.showBio) 'Bio',
                ])
                  FilterChip(
                    label: Text(field),
                    selected: fields.contains(field),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        fields.add(field);
                      } else {
                        fields.remove(field);
                      }
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Bluetooth preview',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (data.isEmpty)
                    const Text(
                      'Your profile is private. No card will be shared.',
                    ),
                  for (final key in [
                    'displayName',
                    'handle',
                    'roleLabel',
                    'headline',
                    'bio',
                    'statusLabel',
                    'availabilityTag',
                    'skills',
                    'interests',
                  ])
                    if (data[key] case final Object value
                        when (value is List
                            ? value.isNotEmpty
                            : value.toString().isNotEmpty))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          value is List ? value.join(' · ') : value.toString(),
                          style: key == 'displayName'
                              ? Theme.of(context).textTheme.titleLarge
                              : null,
                        ),
                      ),
                ],
              ),
            ),
          ),
          const Text(
            'Bluetooth may shorten long cards. Previously seen details may remain on other phones.',
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.pop(context, card),
            child: const Text('Use this card'),
          ),
        ],
      ),
    );
  }
}

const openTopics = [
  'Coffee',
  'Portfolio reviews',
  'Finding teammates',
  'Business enquiries',
  'Gaming',
  'Collaboration',
];
Future<String?> chooseAvailability(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Open for 10 minutes'),
              subtitle: Text(
                'Choose what to show on nearby phones. You can end early.',
              ),
            ),
            for (final topic in openTopics)
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text(topic),
                onTap: () => Navigator.pop(context, topic),
              ),
          ],
        ),
      ),
    );
