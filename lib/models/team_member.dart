import 'user.dart';

class TeamMember {
  final String id;
  final String name;
  final UserRole role;
  final ProjectRole? projectRole;
  final String userId;
  final String projectId;

  const TeamMember({
    required this.id,
    required this.name,
    required this.role,
    this.projectRole,
    this.userId = '',
    required this.projectId,
  });
}
