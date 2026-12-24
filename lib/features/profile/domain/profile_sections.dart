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
