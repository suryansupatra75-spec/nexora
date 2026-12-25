/// Experience entry mirroring `public.experiences`.
class ExperienceEntry {
  const ExperienceEntry({
    required this.id,
    required this.title,
    required this.organization,
    this.description = '',
    this.startDate = '',
    this.endDate = '',
    this.isCurrent = false,
  });

  final String id;
  final String title;
  final String organization;
  final String description;
  final String startDate;
  final String endDate;
  final bool isCurrent;

  ExperienceEntry copyWith({
    String? title,
    String? organization,
    String? description,
    String? startDate,
    String? endDate,
    bool? isCurrent,
  }) {
    return ExperienceEntry(
      id: id,
      title: title ?? this.title,
      organization: organization ?? this.organization,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isCurrent: isCurrent ?? this.isCurrent,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'organization': organization,
      'description': description,
      'startDate': startDate,
      'endDate': endDate,
      'isCurrent': isCurrent,
    };
  }

  factory ExperienceEntry.fromJson(Map<String, dynamic> json) {
    return ExperienceEntry(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      organization: (json['organization'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      startDate: (json['startDate'] as String?) ?? '',
      endDate: (json['endDate'] as String?) ?? '',
      isCurrent: (json['isCurrent'] as bool?) ?? false,
    );
  }
}

/// Education entry mirroring `public.education`.
class EducationEntry {
  const EducationEntry({
    required this.id,
    required this.institution,
    this.program = '',
    this.description = '',
    this.startYear = '',
    this.endYear = '',
  });

  final String id;
  final String institution;
  final String program;
  final String description;
  final String startYear;
  final String endYear;

  EducationEntry copyWith({
    String? institution,
    String? program,
    String? description,
    String? startYear,
    String? endYear,
  }) {
    return EducationEntry(
      id: id,
      institution: institution ?? this.institution,
      program: program ?? this.program,
      description: description ?? this.description,
      startYear: startYear ?? this.startYear,
      endYear: endYear ?? this.endYear,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'institution': institution,
      'program': program,
      'description': description,
      'startYear': startYear,
      'endYear': endYear,
    };
  }

  factory EducationEntry.fromJson(Map<String, dynamic> json) {
    return EducationEntry(
      id: (json['id'] as String?) ?? '',
      institution: (json['institution'] as String?) ?? '',
      program: (json['program'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      startYear: (json['startYear'] as String?) ?? '',
      endYear: (json['endYear'] as String?) ?? '',
    );
  }
}

/// Project showcase entry mirroring `public.projects`.
class ProjectEntry {
  const ProjectEntry({
    required this.id,
    required this.title,
    this.description = '',
    this.technologies = const [],
    this.roleLabel = '',
    this.projectUrl = '',
    this.repoUrl = '',
    this.isPublic = true,
  });

  final String id;
  final String title;
  final String description;
  final List<String> technologies;
  final String roleLabel;
  final String projectUrl;
  final String repoUrl;
  final bool isPublic;

  ProjectEntry copyWith({
    String? title,
    String? description,
    List<String>? technologies,
    String? roleLabel,
    String? projectUrl,
    String? repoUrl,
    bool? isPublic,
  }) {
    return ProjectEntry(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      technologies: technologies ?? this.technologies,
      roleLabel: roleLabel ?? this.roleLabel,
      projectUrl: projectUrl ?? this.projectUrl,
      repoUrl: repoUrl ?? this.repoUrl,
      isPublic: isPublic ?? this.isPublic,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'technologies': technologies,
      'roleLabel': roleLabel,
      'projectUrl': projectUrl,
      'repoUrl': repoUrl,
      'isPublic': isPublic,
    };
  }

  factory ProjectEntry.fromJson(Map<String, dynamic> json) {
    final rawTech = json['technologies'];
    final techs = rawTech is List
        ? rawTech
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : const <String>[];
    return ProjectEntry(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      technologies: techs,
      roleLabel: (json['roleLabel'] as String?) ?? '',
      projectUrl: (json['projectUrl'] as String?) ?? '',
      repoUrl: (json['repoUrl'] as String?) ?? '',
      isPublic: (json['isPublic'] as bool?) ?? true,
    );
  }
}

/// Structured result returned from Screen 11 (Skills & Interests Editor).
class SkillsInterestsResult {
  const SkillsInterestsResult({
    required this.offeredSkills,
    required this.wantedSkills,
    required this.interests,
  });

  final List<String> offeredSkills;
  final List<String> wantedSkills;
  final List<String> interests;
}

/// Structured result returned from Screen 12 (Experience & Education).
class ExperienceEducationResult {
  const ExperienceEducationResult({
    required this.experiences,
    required this.education,
  });

  final List<ExperienceEntry> experiences;
  final List<EducationEntry> education;
}
