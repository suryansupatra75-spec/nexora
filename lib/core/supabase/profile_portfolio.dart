import 'package:uuid/uuid.dart';

import '../../features/profile/domain/user_profile.dart';

typedef PortfolioRows = Map<String, List<Map<String, dynamic>>>;

const portfolioTables = [
  'social_links',
  'experiences',
  'education',
  'projects',
];

String? profileDate(String value) {
  final raw = value.trim();
  if (raw.isEmpty) return null;
  final normalized = raw.length == 4
      ? '$raw-01-01'
      : raw.length == 7
          ? '$raw-01'
          : raw;
  final date = DateTime.tryParse(normalized);
  if (date == null || date.toIso8601String().split('T').first != normalized) {
    throw const FormatException('Use YYYY, YYYY-MM or YYYY-MM-DD.');
  }
  return normalized;
}

/// Old editor IDs like exp-1 are local to one person. Stable UUIDs let a
/// retry update the same row without duplicating it across devices.
String portfolioId(String user, String table, String id) {
  if (RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')
      .hasMatch(id)) {
    return id;
  }
  return const Uuid().v5(user, '$table/$id');
}

PortfolioRows portfolioRows(UserProfile profile) {
  Map<String, dynamic> key(String table, String id) => {
        'user_id': profile.id,
        'id': portfolioId(profile.id, table, id),
      };
  return {
    'social_links': [
      for (final link in profile.socialLinks)
        {
          ...key('social_links', link.id),
          'platform': link.platform.name,
          'label': link.label,
          'url': link.url,
          'is_visible': link.isVisible,
          'display_order': link.displayOrder,
        },
    ],
    'experiences': [
      for (final item in profile.experiences)
        {
          ...key('experiences', item.id),
          'title': item.title,
          'organization': item.organization,
          'description': item.description,
          'start_date': profileDate(item.startDate),
          'end_date': item.isCurrent ? null : profileDate(item.endDate),
          'is_current': item.isCurrent,
        },
    ],
    'education': [
      for (final item in profile.education)
        {
          ...key('education', item.id),
          'institution': item.institution,
          'program': item.program,
          'description': item.description,
          'start_year': int.tryParse(item.startYear),
          'end_year': int.tryParse(item.endYear),
        },
    ],
    'projects': [
      for (final item in profile.projects)
        {
          ...key('projects', item.id),
          'title': item.title,
          'description': item.description,
          'technologies': item.technologies,
          'role_label': item.roleLabel,
          'project_url': item.projectUrl.isEmpty ? null : item.projectUrl,
          'repo_url': item.repoUrl.isEmpty ? null : item.repoUrl,
          'is_public': item.isPublic,
        },
    ],
  };
}

Map<String, List<String>> portfolioIds(UserProfile p) => {
      'social_links': p.socialLinks.map((e) => e.id).toList(),
      'experiences': p.experiences.map((e) => e.id).toList(),
      'education': p.education.map((e) => e.id).toList(),
      'projects': p.projects.map((e) => e.id).toList(),
    };

UserProfile readPortfolio(UserProfile base, Map<String, dynamic> row) {
  List<Map<String, dynamic>> rows(String table) =>
      (row[table] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
  final links = rows('social_links')
    ..sort(
      (a, b) => (a['display_order'] as int? ?? 0)
          .compareTo(b['display_order'] as int? ?? 0),
    );
  return UserProfile.fromLocalJson({
    ...base.toLocalJson(),
    'socialLinks': [
      for (final link in links)
        {
          ...link,
          'isVisible': link['is_visible'] == true,
          'displayOrder': link['display_order'],
        },
    ],
    'experiences': [
      for (final item in rows('experiences'))
        {
          ...item,
          'startDate': item['start_date'],
          'endDate': item['end_date'],
          'isCurrent': item['is_current'],
        },
    ],
    'education': [
      for (final item in rows('education'))
        {
          ...item,
          'startYear': item['start_year']?.toString(),
          'endYear': item['end_year']?.toString(),
        },
    ],
    'projects': [
      for (final item in rows('projects'))
        {
          ...item,
          'roleLabel': item['role_label'],
          'projectUrl': item['project_url'],
          'repoUrl': item['repo_url'],
          'isPublic': item['is_public'] == true,
        },
    ],
  });
}
