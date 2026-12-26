enum UserRole { builder, engineer, contractor, projectManager, viewer }

enum RegistrationCategory {
  engineer,
  contractor,
  projectManager,
  builder,
  stakeholder,
  viewer,
}

enum ProjectType { private, government }

enum ProjectRole {
  builder,
  planningEngineer,
  engineer,
  contractor,
  projectManager,
  stakeholder,
  viewer,
  executiveEngineer,
  teamEngineer,
  governmentContractor,
  juniorEngineer,
  deputyEngineer,
  subcontractor,
}

extension ProjectRoleLabels on ProjectRole {
  String get label => switch (this) {
    ProjectRole.builder => 'Builder',
    ProjectRole.planningEngineer => 'Planning Engineer',
    ProjectRole.engineer => 'Engineer',
    ProjectRole.contractor => 'Contractor',
    ProjectRole.projectManager => 'Project Manager',
    ProjectRole.stakeholder => 'Stakeholder',
    ProjectRole.viewer => 'Viewer',
    ProjectRole.executiveEngineer => 'Executive Engineer',
    ProjectRole.teamEngineer => 'Team Engineer',
    ProjectRole.governmentContractor => 'Government Contractor',
    ProjectRole.juniorEngineer => 'Junior Engineer',
    ProjectRole.deputyEngineer => 'Deputy Engineer',
    ProjectRole.subcontractor => 'Subcontractor',
  };

  RegistrationCategory get category => switch (this) {
    ProjectRole.builder => RegistrationCategory.builder,
    ProjectRole.planningEngineer ||
    ProjectRole.engineer ||
    ProjectRole.teamEngineer ||
    ProjectRole.juniorEngineer ||
    ProjectRole.deputyEngineer ||
    ProjectRole.executiveEngineer => RegistrationCategory.engineer,
    ProjectRole.contractor ||
    ProjectRole.governmentContractor ||
    ProjectRole.subcontractor => RegistrationCategory.contractor,
    ProjectRole.projectManager => RegistrationCategory.projectManager,
    ProjectRole.stakeholder => RegistrationCategory.stakeholder,
    ProjectRole.viewer => RegistrationCategory.viewer,
  };
}

List<ProjectRole> projectRolesFor(ProjectType type) =>
    type == ProjectType.private
    ? [
        ProjectRole.builder,
        ProjectRole.planningEngineer,
        ProjectRole.engineer,
        ProjectRole.contractor,
        ProjectRole.projectManager,
        ProjectRole.stakeholder,
        ProjectRole.viewer,
      ]
    : [
        ProjectRole.executiveEngineer,
        ProjectRole.teamEngineer,
        ProjectRole.governmentContractor,
        ProjectRole.juniorEngineer,
        ProjectRole.deputyEngineer,
        ProjectRole.subcontractor,
        ProjectRole.projectManager,
        ProjectRole.stakeholder,
        ProjectRole.viewer,
      ];

class User {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final RegistrationCategory? registrationCategory;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.registrationCategory,
  });
}
