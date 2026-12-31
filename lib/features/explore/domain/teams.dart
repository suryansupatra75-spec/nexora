class TeamApplication {
  TeamApplication.fromJson(Map<String, dynamic> row)
      : person = row['person'] as String,
        name = row['name'] as String,
        status = row['status'] as String,
        pitch = row['pitch'] as String,
        role = row['role'] as String;

  final String person, name, status, pitch, role;
}

class Team {
  Team.fromJson(Map<String, dynamic> row)
      : id = row['id'] as String,
        owner = row['owner'] as String,
        name = row['name'] as String,
        title = row['title'] as String,
        brief = row['brief'] as String,
        roles = List<String>.from(row['roles'] as List),
        filled = Set<String>.from(row['filled'] as List),
        applications = (row['applications'] as List)
            .map((a) => TeamApplication.fromJson(a as Map<String, dynamic>))
            .toList();

  final String id, owner, name, title, brief;
  final List<String> roles;
  final Set<String> filled;
  final List<TeamApplication> applications;

  bool involves(String userId) =>
      owner == userId || applications.any((a) => a.person == userId);

  static List<String>? parseRoles(String raw) {
    final roles = raw.split(',').map((s) => s.trim()).toList();
    if (roles.length > 8 ||
        roles.any((s) => s.length < 2 || s.length > 36) ||
        roles.map((s) => s.toLowerCase()).toSet().length != roles.length) {
      return null;
    }
    return roles;
  }
}
