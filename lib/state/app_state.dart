import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/activity_event.dart';
import '../models/project.dart';
import '../models/project_task.dart';
import '../models/project_resource.dart';
import '../models/report.dart';
import '../models/site_report.dart';
import '../models/team_member.dart';
import '../models/user.dart';
import '../services/storage_service.dart';

class ProjectQuery {
  final String id;
  final String projectId;
  final String subject;
  final String message;
  final String submittedBy;
  final String submittedById;
  final UserRole submittedByRole;
  final ProjectRole? recipientRole;
  final String? forwardedFrom;
  final List<String> forwardingHistory;
  final DateTime createdAt;
  final String status;
  final String? response;
  final DateTime? respondedAt;
  final String? respondedBy;

  const ProjectQuery({
    required this.id,
    this.projectId = '',
    required this.subject,
    required this.message,
    required this.submittedBy,
    required this.submittedById,
    required this.submittedByRole,
    this.recipientRole,
    this.forwardedFrom,
    this.forwardingHistory = const [],
    required this.createdAt,
    this.status = 'Awaiting Response',
    this.response,
    this.respondedAt,
    this.respondedBy,
  });

  ProjectQuery copyWith({
    String? id,
    String? projectId,
    String? subject,
    String? message,
    String? submittedBy,
    String? submittedById,
    UserRole? submittedByRole,
    ProjectRole? recipientRole,
    String? forwardedFrom,
    List<String>? forwardingHistory,
    DateTime? createdAt,
    String? status,
    String? response,
    bool clearResponse = false,
    DateTime? respondedAt,
    bool clearRespondedAt = false,
    String? respondedBy,
    bool clearRespondedBy = false,
  }) {
    return ProjectQuery(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      subject: subject ?? this.subject,
      message: message ?? this.message,
      submittedBy: submittedBy ?? this.submittedBy,
      submittedById: submittedById ?? this.submittedById,
      submittedByRole: submittedByRole ?? this.submittedByRole,
      recipientRole: recipientRole ?? this.recipientRole,
      forwardedFrom: forwardedFrom ?? this.forwardedFrom,
      forwardingHistory: forwardingHistory ?? this.forwardingHistory,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      response: clearResponse ? null : response ?? this.response,
      respondedAt: clearRespondedAt ? null : respondedAt ?? this.respondedAt,
      respondedBy: clearRespondedBy ? null : respondedBy ?? this.respondedBy,
    );
  }
}

class AppState extends ChangeNotifier {
  AppState({StorageService? storageService})
    : _storage = storageService ?? StorageService();

  final StorageService _storage;

  UserRole? _selectedRole;
  String? _activeUserId;
  RegistrationCategory? _registrationCategory;
  Project? _selectedProject;

  bool _isInitialized = false;
  bool _rememberMe = false;

  // ---------------------------------------------------------------------------
  // Team management state
  // ---------------------------------------------------------------------------

  final List<TeamMember> _teamMembers = List<TeamMember>.from(
    MockData.teamMembers,
  );

  // ---------------------------------------------------------------------------
  // Report state
  // ---------------------------------------------------------------------------

  final List<Report> _reports = List<Report>.from(MockData.reports);

  final List<SiteReport> _siteReports = [];

  // ---------------------------------------------------------------------------
  // Query state
  // ---------------------------------------------------------------------------

  final List<ProjectQuery> _queries = [];
  final List<User> _registeredUsers = List<User>.from(MockData.users);
  final Map<String, Project> _createdProjects = {};
  final Map<String, ProjectRole> _projectRoles = {};
  final Map<String, ({String inviterId, ProjectRole role})> _invitations = {};
  final _milestones =
      <String, List<({String title, DateTime date, bool complete})>>{};

  List<({String title, DateTime date, bool complete})> milestonesFor(
    String projectId,
  ) => List.unmodifiable(_milestones[projectId] ?? []);

  void saveMilestone(
    String projectId, {
    int? index,
    required String title,
    required DateTime date,
    required bool complete,
  }) {
    if (!canManagePlan || !canAccessProject(projectId)) {
      throw StateError('Only an assigned planner can edit milestones.');
    }
    if (title.trim().isEmpty) throw ArgumentError('Enter a milestone name.');
    final entries = _milestones.putIfAbsent(projectId, () => []);
    final milestone = (title: title.trim(), date: date, complete: complete);
    if (index == null) {
      entries.add(milestone);
    } else {
      entries[index] = milestone;
    }
    _recordEvent(projectId, 'Milestone updated', milestone.title);
    notifyListeners();
  }

  double? publishedProjectProgress(String projectId) {
    final tasks = tasksForProject(projectId);
    if (tasks.isEmpty) return null;
    final completed = reportsForProject(projectId)
        .where(
          (report) =>
              report.status == ReportStatus.published && report.taskComplete,
        )
        .map((report) => report.taskId)
        .toSet();
    return tasks.where((task) => completed.contains(task.id)).length *
        100 /
        tasks.length;
  }

  Iterable<ProjectTask> scheduleWarnings(ProjectTask task) =>
      tasksForProject(task.projectId).where(
        (predecessor) =>
            task.predecessorIds.contains(predecessor.id) &&
            (task.currentStart.isBefore(predecessor.currentFinish) ||
                predecessor.status != ProjectTaskStatus.complete),
      );

  final List<ProjectTask> _tasks = [];
  final List<ProjectResource> _resources = [];
  final List<ActivityEvent> _events = [];

  List<Project> get allProjects => [
    ...MockData.projects,
    ..._createdProjects.values,
  ];
  List<User> get registeredUsers => List.unmodifiable(_registeredUsers);
  RegistrationCategory? get registrationCategory => _registrationCategory;
  Map<String, ({String inviterId, ProjectRole role})> get pendingInvitations =>
      Map.unmodifiable(_invitations);
  List<String> get pendingInvitationIds => List.unmodifiable(
    _invitations.keys.where((id) => id.endsWith(':${currentUserId ?? ''}')),
  );
  ProjectRole? projectRoleFor(String projectId) =>
      _projectRoles['$projectId:${currentUserId ?? ''}'];

  ProjectRole? get activeProjectRole {
    final project = _selectedProject;
    if (project == null) return null;
    final invited = projectRoleFor(project.id);
    if (invited != null) return invited;
    if (project.type != ProjectType.private) return null;
    return switch (_selectedRole) {
      UserRole.builder => ProjectRole.builder,
      UserRole.engineer => ProjectRole.planningEngineer,
      UserRole.contractor => ProjectRole.contractor,
      UserRole.projectManager => ProjectRole.projectManager,
      UserRole.viewer => ProjectRole.viewer,
      null => null,
    };
  }

  bool canCreateProject(ProjectType type) => type == ProjectType.private
      ? _registrationCategory == RegistrationCategory.builder
      : _registrationCategory == RegistrationCategory.engineer;

  Future<void> registerDemoUser({
    required String name,
    required String email,
    required RegistrationCategory category,
  }) async {
    if (_registeredUsers.any(
      (user) => user.email.toLowerCase() == email.trim().toLowerCase(),
    )) {
      throw StateError('An account with this email already exists.');
    }
    final id = 'user_${DateTime.now().microsecondsSinceEpoch}';
    final role = switch (category) {
      RegistrationCategory.builder => UserRole.builder,
      RegistrationCategory.engineer => UserRole.engineer,
      RegistrationCategory.contractor => UserRole.contractor,
      RegistrationCategory.projectManager => UserRole.projectManager,
      RegistrationCategory.stakeholder ||
      RegistrationCategory.viewer => UserRole.viewer,
    };
    _registeredUsers.add(
      User(
        id: id,
        name: name.trim(),
        email: email.trim().toLowerCase(),
        role: role,
        registrationCategory: category,
      ),
    );
    _selectedRole = role;
    _registrationCategory = category;
    _activeUserId = id;
    _selectedProject = null;
    notifyListeners();
  }

  Project createProject({
    required String name,
    required String location,
    required String description,
    required ProjectType type,
    int? submissionIntervalDays,
    double? siteLatitude,
    double? siteLongitude,
    double? siteRadiusMeters,
  }) {
    if (!canCreateProject(type)) {
      throw StateError(
        type == ProjectType.private
            ? 'Only a registered Builder can create a private project.'
            : 'Only a registered Engineer can create a government project as its Executive Engineer.',
      );
    }
    final id = 'project_${DateTime.now().microsecondsSinceEpoch}';
    final project = Project(
      id: id,
      name: name.trim(),
      location: location.trim(),
      description: description.trim(),
      type: type,
      creatorId: currentUserId ?? '',
      createdAt: DateTime.now(),
      submissionIntervalDays: submissionIntervalDays,
      siteLatitude: siteLatitude,
      siteLongitude: siteLongitude,
      siteRadiusMeters: siteRadiusMeters,
    );
    _createdProjects[id] = project;
    _recordEvent(
      id,
      'Project created',
      '${project.type.name} project created.',
    );
    _projectRoles['$id:${currentUserId ?? ''}'] = type == ProjectType.private
        ? ProjectRole.builder
        : ProjectRole.executiveEngineer;
    _selectedProject = project;
    notifyListeners();
    return project;
  }

  void inviteUser({
    required String projectId,
    required String userId,
    required ProjectRole projectRole,
  }) {
    final project = allProjects
        .where((item) => item.id == projectId)
        .firstOrNull;
    final user = _registeredUsers
        .where((item) => item.id == userId)
        .firstOrNull;
    if (project == null || user == null) {
      throw StateError('Project or registered user not found.');
    }
    if (project.creatorId != currentUserId) {
      throw StateError('Only the project creator can invite members.');
    }
    if (!projectRolesFor(project.type).contains(projectRole)) {
      throw StateError('This role is not available in this project type.');
    }
    final category =
        user.registrationCategory ??
        switch (user.role) {
          UserRole.builder => RegistrationCategory.builder,
          UserRole.engineer => RegistrationCategory.engineer,
          UserRole.contractor => RegistrationCategory.contractor,
          UserRole.projectManager => RegistrationCategory.projectManager,
          UserRole.viewer => RegistrationCategory.viewer,
        };
    if (category != projectRole.category) {
      throw StateError(
        'This account category is not compatible with the selected project role.',
      );
    }
    _invitations['$projectId:$userId'] = (
      inviterId: currentUserId ?? '',
      role: projectRole,
    );
    _recordEvent(
      projectId,
      'Invitation sent',
      '${user.name} invited as ${projectRole.label}.',
    );
    notifyListeners();
  }

  void acceptInvitation(String projectId) {
    final key = '$projectId:${currentUserId ?? ''}';
    if (!_invitations.containsKey(key)) {
      throw StateError('No invitation found.');
    }
    final invitation = _invitations[key];
    if (invitation == null) throw StateError('No invitation found.');
    _projectRoles[key] = invitation.role;
    final account = _registeredUsers
        .where((user) => user.id == currentUserId)
        .firstOrNull;
    if (account != null) {
      final role = switch (invitation.role.category) {
        RegistrationCategory.builder => UserRole.builder,
        RegistrationCategory.engineer => UserRole.engineer,
        RegistrationCategory.contractor => UserRole.contractor,
        RegistrationCategory.projectManager => UserRole.projectManager,
        RegistrationCategory.stakeholder ||
        RegistrationCategory.viewer => UserRole.viewer,
      };
      _teamMembers.removeWhere(
        (member) =>
            member.projectId == projectId && member.userId == account.id,
      );
      _teamMembers.add(
        TeamMember(
          id: 'tm_${projectId}_${account.id}',
          name: account.name,
          role: role,
          projectRole: invitation.role,
          userId: account.id,
          projectId: projectId,
        ),
      );
    }
    _invitations.remove(key);
    _recordEvent(
      projectId,
      'Invitation accepted',
      '${account?.name ?? 'Member'} joined as ${invitation.role.label}.',
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Session state
  // ---------------------------------------------------------------------------

  UserRole? get selectedRole {
    final projectRole = activeProjectRole;
    if (projectRole == null) return _selectedRole;
    return switch (projectRole) {
      ProjectRole.builder => UserRole.builder,
      ProjectRole.planningEngineer ||
      ProjectRole.engineer ||
      ProjectRole.executiveEngineer ||
      ProjectRole.teamEngineer ||
      ProjectRole.juniorEngineer ||
      ProjectRole.deputyEngineer => UserRole.engineer,
      ProjectRole.contractor ||
      ProjectRole.governmentContractor ||
      ProjectRole.subcontractor => UserRole.contractor,
      ProjectRole.projectManager => UserRole.projectManager,
      ProjectRole.stakeholder || ProjectRole.viewer => UserRole.viewer,
    };
  }

  Project? get selectedProject => _selectedProject;

  bool get isInitialized => _isInitialized;

  bool get rememberMe => _rememberMe;

  bool get isLoggedIn => _selectedRole != null;

  String? get currentUserId {
    final activeId = _activeUserId;
    if (activeId != null) return activeId;
    final role = _selectedRole;
    if (role == null) return null;
    for (final user in _registeredUsers) {
      if (user.role == role) return user.id;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Team getters
  // ---------------------------------------------------------------------------

  List<TeamMember> get teamMembers =>
      List<TeamMember>.unmodifiable(_teamMembers);

  List<TeamMember> teamMembersForProject(String projectId) {
    return _teamMembers
        .where((member) => member.projectId == projectId)
        .toList(growable: false);
  }

  TeamMember? getTeamMember(String memberId) {
    for (final member in _teamMembers) {
      if (member.id == memberId) {
        return member;
      }
    }

    return null;
  }

  List<ProjectTask> tasksForProject(String projectId) =>
      List.unmodifiable(_tasks.where((task) => task.projectId == projectId));
  List<ProjectResource> resourcesForProject(String projectId) =>
      List.unmodifiable(
        _resources.where((resource) => resource.projectId == projectId),
      );
  void issueReminder(String projectId) {
    if (selectedRole != UserRole.projectManager ||
        !canAccessProject(projectId)) {
      throw StateError(
        'Only an assigned project manager can issue a reminder.',
      );
    }
    _recordEvent(
      projectId,
      'Progress reminder recorded',
      'Project manager requested an update. Delivery is local demo activity only.',
    );
    notifyListeners();
  }

  List<ActivityEvent> get activityEvents => List.unmodifiable(_events);
  List<ActivityEvent> eventsForProject(String projectId) =>
      List.unmodifiable(_events.where((event) => event.projectId == projectId));
  void _recordEvent(
    String projectId,
    String title,
    String detail, {
    String? entityId,
  }) {
    _events.insert(
      0,
      ActivityEvent(
        id: 'event_${DateTime.now().microsecondsSinceEpoch}',
        projectId: projectId,
        title: title,
        detail: detail,
        actor: _currentUserName(),
        createdAt: DateTime.now(),
        entityId: entityId,
      ),
    );
  }

  bool get canManagePlan =>
      selectedRole == UserRole.builder || selectedRole == UserRole.engineer;
  bool get canManageResources =>
      selectedRole == UserRole.builder ||
      selectedRole == UserRole.engineer ||
      selectedRole == UserRole.contractor;

  ProjectTask addProjectTask({
    required String projectId,
    required String wbsCode,
    required String name,
    required ProjectRole assigneeRole,
    required DateTime start,
    required DateTime finish,
    List<String> predecessorIds = const [],
  }) {
    if (!canManagePlan || !canAccessProject(projectId)) {
      throw StateError('Your project role cannot edit this project plan.');
    }
    if (name.trim().isEmpty ||
        wbsCode.trim().isEmpty ||
        finish.isBefore(start) ||
        predecessorIds.toSet().length != predecessorIds.length ||
        predecessorIds.contains('')) {
      throw ArgumentError('Enter a task name, WBS code, and valid dates.');
    }
    final projectTasks = _tasks
        .where((task) => task.projectId == projectId)
        .toList();
    final knownIds = projectTasks.map((task) => task.id).toSet();
    if (predecessorIds.any((id) => !knownIds.contains(id))) {
      throw ArgumentError('Dependencies must reference tasks in this project.');
    }
    final task = ProjectTask(
      id: 'task_${DateTime.now().microsecondsSinceEpoch}',
      projectId: projectId,
      wbsCode: wbsCode.trim(),
      name: name.trim(),
      assigneeRole: assigneeRole,
      baselineStart: start,
      baselineFinish: finish,
      currentStart: start,
      currentFinish: finish,
      predecessorIds: predecessorIds,
    );
    _tasks.add(task);
    _recordEvent(
      projectId,
      'Plan updated',
      'WBS ${task.wbsCode}: ${task.name} added.',
    );
    notifyListeners();
    return task;
  }

  void rescheduleTask(
    String taskId, {
    required DateTime start,
    required DateTime finish,
    List<String>? predecessorIds,
  }) {
    if (!canManagePlan || finish.isBefore(start)) {
      throw StateError(
        'A valid current schedule can only be set by an authorized planner.',
      );
    }
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index < 0) throw StateError('Task not found.');
    final task = _tasks[index];
    if (!canAccessProject(task.projectId)) {
      throw StateError('Project membership is required.');
    }
    final links = predecessorIds ?? task.predecessorIds;
    final byId = {
      for (final item in tasksForProject(task.projectId)) item.id: item,
    };
    if (links.toSet().length != links.length ||
        links.any((id) => !byId.containsKey(id))) {
      throw ArgumentError(
        'Dependencies must be unique tasks from this project.',
      );
    }
    final pending = [...links];
    final visited = <String>{};
    while (pending.isNotEmpty) {
      final id = pending.removeLast();
      if (id == taskId) {
        throw ArgumentError('These dependencies would create a cycle.');
      }
      if (visited.add(id)) pending.addAll(byId[id]!.predecessorIds);
    }
    _tasks[index] = task.copyWith(
      currentStart: start,
      currentFinish: finish,
      predecessorIds: List.unmodifiable(links),
    );
    _recordEvent(
      _tasks[index].projectId,
      'Task rescheduled',
      '${_tasks[index].name}: current dates changed; baseline retained.',
    );
    notifyListeners();
  }

  void updateTaskProgress(
    String taskId, {
    required double progress,
    required ProjectTaskStatus status,
  }) {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index < 0) throw StateError('Task not found.');
    final task = _tasks[index];
    final assignedRole =
        _projectRoles['${task.projectId}:${currentUserId ?? ''}'];
    final authority =
        assignedRole == ProjectRole.builder ||
        assignedRole == ProjectRole.executiveEngineer ||
        assignedRole == ProjectRole.deputyEngineer ||
        assignedRole == ProjectRole.juniorEngineer ||
        assignedRole == ProjectRole.teamEngineer ||
        (assignedRole == null && selectedRole == UserRole.builder);
    if (assignedRole != task.assigneeRole && !authority) {
      throw StateError(
        'Only the assigned project role or its authority can update task progress.',
      );
    }
    _tasks[index] = _tasks[index].copyWith(
      progress: progress.clamp(0, 100).toDouble(),
      status: status,
    );
    _recordEvent(
      _tasks[index].projectId,
      'Task progress updated',
      '${_tasks[index].name}: ${status.name}.',
    );
    notifyListeners();
  }

  void recordResource({
    required String projectId,
    required String name,
    required String category,
    required String unit,
    required double estimatedQuantity,
    required double usedQuantity,
    required double estimatedUnitCost,
    required double actualUnitCost,
    String notes = '',
    String? resourceId,
  }) {
    if (!canManageResources || !canAccessProject(projectId)) {
      throw StateError(
        'Your project role cannot update resources for this project.',
      );
    }
    if (name.trim().isEmpty ||
        unit.trim().isEmpty ||
        estimatedQuantity < 0 ||
        usedQuantity < 0 ||
        estimatedUnitCost < 0 ||
        actualUnitCost < 0) {
      throw ArgumentError(
        'Enter valid non-negative resource quantities and costs.',
      );
    }
    final id =
        resourceId ?? 'resource_${DateTime.now().microsecondsSinceEpoch}';
    _resources.removeWhere((item) => item.id == id);
    _resources.insert(
      0,
      ProjectResource(
        id: id,
        projectId: projectId,
        name: name.trim(),
        category: category,
        unit: unit.trim(),
        estimatedQuantity: estimatedQuantity,
        usedQuantity: usedQuantity,
        estimatedUnitCost: estimatedUnitCost,
        actualUnitCost: actualUnitCost,
        updatedBy: _currentUserName(),
        updatedAt: DateTime.now(),
        notes: notes.trim(),
      ),
    );
    _recordEvent(
      projectId,
      'Resource estimate updated',
      '$name: $usedQuantity $unit used.',
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Report getters
  // ---------------------------------------------------------------------------

  List<Report> get reports => List<Report>.unmodifiable(_reports);

  List<SiteReport> get siteReports =>
      List<SiteReport>.unmodifiable(_siteReports);

  List<SiteReport> get mySiteReports {
    final userId = currentUserId;
    if (userId == null) return const [];

    return _siteReports
        .where((report) => report.contractorId == userId)
        .toList(growable: false);
  }

  List<Report> reportsForProject(String projectId) {
    return _reports
        .where((report) => report.projectId == projectId)
        .toList(growable: false);
  }

  List<Report> reportsByStatus(ReportStatus status) {
    return _reports
        .where((report) => report.status == status)
        .toList(growable: false);
  }

  List<Report> reportsByAuthor(String authorId) {
    return _reports
        .where((report) => report.authorId == authorId)
        .toList(growable: false);
  }

  List<Report> get publishedReports {
    return reportsByStatus(ReportStatus.published);
  }

  List<Report> get withdrawnReports {
    return reportsByStatus(ReportStatus.withdrawn);
  }

  List<Report> get engineerReviewReports {
    return reportsByStatus(ReportStatus.engineerReview);
  }

  List<Report> get builderReviewReports {
    return reportsByStatus(ReportStatus.builderReview);
  }

  List<Report> get contractorRevisionReports {
    return reportsByStatus(ReportStatus.contractorRevision);
  }

  List<Report> get engineerRevisionReports {
    return reportsByStatus(ReportStatus.engineerRevision);
  }

  List<Report> get readyToPublishReports {
    return reportsByStatus(ReportStatus.readyToPublish);
  }

  Report? getReport(String reportId) {
    for (final report in _reports) {
      if (report.id == reportId) {
        return report;
      }
    }

    return null;
  }

  String? reportFeedback(String reportId) {
    return getReport(reportId)?.feedback;
  }

  String? reportDeclineReason(String reportId) {
    return getReport(reportId)?.declineReason;
  }

  String? reportWithdrawalReason(String reportId) {
    return getReport(reportId)?.withdrawalReason;
  }

  DateTime? reportPublishedAt(String reportId) {
    return getReport(reportId)?.publishedAt;
  }

  DateTime? reportRepublishedAt(String reportId) {
    return getReport(reportId)?.republishedAt;
  }

  // ---------------------------------------------------------------------------
  // Query getters
  // ---------------------------------------------------------------------------

  List<ProjectQuery> get queries => List<ProjectQuery>.unmodifiable(_queries);

  int get totalQueryCount => _queries.length;

  int get awaitingQueryCount {
    return _queries
        .where((query) => query.status == 'Awaiting Response')
        .length;
  }

  int get respondedQueryCount {
    return _queries.where((query) => query.status == 'Responded').length;
  }

  List<ProjectQuery> get myQueries {
    final role = _selectedRole;

    if (role == null) {
      return const [];
    }

    return _queries
        .where(
          (query) =>
              query.submittedById == currentUserId &&
              (query.projectId.isEmpty ||
                  query.projectId == _selectedProject?.id),
        )
        .toList(growable: false);
  }

  List<ProjectQuery> get incomingQueries {
    final projectRole = activeProjectRole;
    if (projectRole == null) {
      return List.unmodifiable(
        _queries.where(
          (query) =>
              query.recipientRole == null &&
              (query.projectId.isEmpty ||
                  query.projectId == _selectedProject?.id),
        ),
      );
    }
    return List.unmodifiable(
      _queries.where(
        (query) =>
            query.recipientRole == projectRole &&
            query.projectId == _selectedProject?.id,
      ),
    );
  }

  ProjectQuery? getQuery(String queryId) {
    for (final query in _queries) {
      if (query.id == queryId) {
        return query;
      }
    }

    return null;
  }

  List<ProjectQuery> searchQueries(String search) {
    final value = search.trim().toLowerCase();

    if (value.isEmpty) {
      return queries;
    }

    return _queries
        .where(
          (query) =>
              query.subject.toLowerCase().contains(value) ||
              query.message.toLowerCase().contains(value) ||
              query.status.toLowerCase().contains(value) ||
              query.submittedBy.toLowerCase().contains(value) ||
              (query.response?.toLowerCase().contains(value) ?? false),
        )
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Session initialization
  // ---------------------------------------------------------------------------

  Future<void> init() async {
    if (_isInitialized) return;

    _siteReports
      ..clear()
      ..addAll(await _storage.getSiteReports());

    final savedRole = await _storage.getRole();
    final sessionValid = savedRole != null
        ? await _storage.isSessionValid()
        : false;

    _selectedRole = sessionValid ? savedRole : null;
    _rememberMe = sessionValid;

    if (!sessionValid) {
      await _storage.clearSession();
    }

    _isInitialized = true;
    notifyListeners();
  }

  Future<void> setRole(UserRole role) async {
    _selectedRole = role;
    _selectedProject = null;
    _activeUserId = null;
    _registrationCategory = switch (role) {
      UserRole.builder => RegistrationCategory.builder,
      UserRole.engineer => RegistrationCategory.engineer,
      UserRole.contractor => RegistrationCategory.contractor,
      UserRole.projectManager => RegistrationCategory.projectManager,
      UserRole.viewer => RegistrationCategory.viewer,
    };

    await _storage.saveRole(role);

    _rememberMe = true;

    notifyListeners();
  }

  Future<void> login({
    required UserRole role,
    required bool rememberMe,
    String? email,
  }) async {
    _selectedRole = role;
    final account = email == null
        ? null
        : _registeredUsers
              .where(
                (u) =>
                    u.email.toLowerCase() == email.trim().toLowerCase() &&
                    u.role == role,
              )
              .firstOrNull;
    _activeUserId = account?.id;
    _registrationCategory =
        account?.registrationCategory ??
        switch (role) {
          UserRole.builder => RegistrationCategory.builder,
          UserRole.engineer => RegistrationCategory.engineer,
          UserRole.contractor => RegistrationCategory.contractor,
          UserRole.projectManager => RegistrationCategory.projectManager,
          UserRole.viewer => RegistrationCategory.viewer,
        };

    _rememberMe = rememberMe;
    _selectedProject = null;

    await _storage.saveSession(role, rememberMe: rememberMe);

    notifyListeners();
  }

  Future<void> changeRole() async {
    _selectedRole = null;
    _activeUserId = null;
    _registrationCategory = null;
    _selectedProject = null;
    _rememberMe = false;

    await _storage.clearSession();

    notifyListeners();
  }

  bool canAccessProject(String projectId) {
    final id = currentUserId;
    if (id == null) return false;
    final project = allProjects
        .where((item) => item.id == projectId)
        .firstOrNull;
    if (project == null) return false;
    if (project.creatorId == id ||
        _projectRoles.containsKey('$projectId:$id')) {
      return true;
    }
    return _teamMembers.any(
      (member) =>
          member.projectId == projectId &&
          (member.userId == id ||
              (member.userId.isEmpty &&
                  MockData.users.any(
                    (user) => user.id == id && user.role == member.role,
                  ))),
    );
  }

  void selectProject(Project project) {
    if (!canAccessProject(project.id)) {
      throw StateError('You do not have membership in this project.');
    }
    _selectedProject = project;
    notifyListeners();
  }

  double _distanceMeters(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusMeters = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.pow(math.sin(dLon / 2), 2);
    return earthRadiusMeters *
        2 *
        math.asin(math.sqrt(a.clamp(0, 1).toDouble()));
  }

  Future<void> addSiteReport(SiteReport report) async {
    if (_selectedRole != UserRole.contractor) {
      throw StateError('Only contractors can submit site reports.');
    }
    if (report.contractorId != currentUserId) {
      throw StateError(
        'The site report contractor does not match the session.',
      );
    }
    final project = allProjects
        .where((item) => item.id == report.projectId)
        .firstOrNull;
    if (project == null) {
      throw StateError('The site report project is not available.');
    }
    if (!canAccessProject(project.id)) {
      throw StateError('You are not assigned to this project.');
    }
    final assignedRole = projectRoleFor(project.id);
    if (project.type == ProjectType.government &&
        assignedRole != ProjectRole.subcontractor) {
      throw StateError(
        'Only an assigned subcontractor can capture government field evidence.',
      );
    }
    if (report.taskId != null &&
        !tasksForProject(project.id).any((task) => task.id == report.taskId)) {
      throw StateError('The selected task is not part of this project.');
    }
    if (report.photoPath.trim().isEmpty ||
        (report.afterPhotoPath?.trim().isEmpty ?? true) ||
        (report.description?.trim().isEmpty ?? true) ||
        report.afterCapturedAt == null ||
        report.afterCapturedAt!.isBefore(report.capturedAt)) {
      throw StateError(
        'Before and after photos, capture times and a work description are required.',
      );
    }
    if (!report.latitude.isFinite ||
        !report.longitude.isFinite ||
        report.latitude < -90 ||
        report.latitude > 90 ||
        report.longitude < -180 ||
        report.longitude > 180) {
      throw StateError('The site report GPS coordinates are invalid.');
    }

    if (project.siteLatitude != null &&
        project.siteLongitude != null &&
        project.siteRadiusMeters != null) {
      final distance = _distanceMeters(
        project.siteLatitude!,
        project.siteLongitude!,
        report.latitude,
        report.longitude,
      );
      if (distance > project.siteRadiusMeters!) {
        throw StateError(
          'Captured location is ${distance.round()} m from the configured project area, outside the ${project.siteRadiusMeters!.round()} m radius.',
        );
      }
    }
    _siteReports.insert(0, report);
    _recordEvent(
      report.projectId,
      'Progress evidence submitted',
      report.description ?? 'Site report captured',
      entityId: 'evidence_${report.id}',
    );
    final initialStage = project.type == ProjectType.government
        ? ProjectRole.teamEngineer
        : ProjectRole.engineer;
    _reports.insert(
      0,
      Report(
        id: 'evidence_${report.id}',
        projectId: report.projectId,
        title:
            'Progress evidence • ${report.capturedAt.day}/${report.capturedAt.month}/${report.capturedAt.year}',
        content: report.description ?? 'Field progress evidence',
        status: ReportStatus.engineerReview,
        reviewStage: initialStage,
        taskId: report.taskId,
        taskComplete: report.taskComplete,
        voiceNotePath: report.voiceNotePath,
        authorId: report.contractorId,
        createdAt: report.capturedAt,
        location:
            '${report.latitude.toStringAsFixed(5)}, ${report.longitude.toStringAsFixed(5)}',
        description: report.description ?? '',
        submittedBy: _currentUserName(),
        submittedAt: DateTime.now(),
        photos: [
          ReportPhoto(
            id: '${report.id}_before',
            url: report.photoPath,
            label: 'Before work',
            geoLatitude: report.latitude,
            geoLongitude: report.longitude,
          ),
          if (report.afterPhotoPath != null)
            ReportPhoto(
              id: '${report.id}_after',
              url: report.afterPhotoPath!,
              label: 'After work',
              geoLatitude: report.latitude,
              geoLongitude: report.longitude,
            ),
        ],
      ),
    );
    try {
      await _storage.saveSiteReports(_siteReports);
    } catch (_) {
      _siteReports.remove(report);
      _reports.removeWhere((item) => item.id == 'evidence_${report.id}');
      _events.removeWhere((event) => event.entityId == 'evidence_${report.id}');
      rethrow;
    }
    notifyListeners();
  }

  Future<void> logout() async {
    _selectedRole = null;
    _activeUserId = null;
    _registrationCategory = null;
    _selectedProject = null;
    _rememberMe = false;

    await _storage.clearSession();

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Team management actions
  // ---------------------------------------------------------------------------

  void addTeamMember({
    required String name,
    required UserRole role,
    required String projectId,
  }) {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) return;

    final member = TeamMember(
      id: 'tm_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmedName,
      role: role,
      projectId: projectId,
    );

    _teamMembers.add(member);
    notifyListeners();
  }

  void updateTeamMemberRole({
    required String memberId,
    required UserRole role,
  }) {
    final index = _teamMembers.indexWhere((member) => member.id == memberId);

    if (index == -1) return;

    final currentMember = _teamMembers[index];

    _teamMembers[index] = TeamMember(
      id: currentMember.id,
      name: currentMember.name,
      role: role,
      projectId: currentMember.projectId,
    );

    notifyListeners();
  }

  void removeTeamMember(String memberId) {
    final index = _teamMembers.indexWhere((member) => member.id == memberId);

    if (index == -1) return;

    _teamMembers.removeAt(index);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Query actions
  // ---------------------------------------------------------------------------

  void addQuery({required String subject, required String message}) {
    final trimmedSubject = subject.trim();
    final trimmedMessage = message.trim();

    if (trimmedSubject.isEmpty || trimmedMessage.isEmpty) {
      return;
    }

    final role = _selectedRole;

    if (role == null) {
      return;
    }

    final query = ProjectQuery(
      id: 'query_${DateTime.now().microsecondsSinceEpoch}',
      projectId: _selectedProject?.id ?? '',
      subject: trimmedSubject,
      message: trimmedMessage,
      submittedBy: _currentUserName(),
      submittedById: currentUserId ?? '',
      submittedByRole: role,
      recipientRole: _nextLowerProjectRole(),
      createdAt: DateTime.now(),
    );

    _queries.insert(0, query);
    _recordEvent(
      query.projectId,
      'Clarification query submitted',
      query.subject,
      entityId: query.id,
    );
    notifyListeners();
  }

  void respondToQuery(String queryId, String response) {
    final trimmedResponse = response.trim();

    if (trimmedResponse.isEmpty) {
      return;
    }

    final role = _selectedRole;

    final index = _queries.indexWhere((query) => query.id == queryId);
    if (role == null || index < 0) return;
    final query = _queries[index];
    final currentProjectRole = activeProjectRole;
    if (query.projectId != _selectedProject?.id ||
        query.recipientRole != currentProjectRole ||
        query.response != null) {
      return;
    }

    if (index == -1) {
      return;
    }

    _queries[index] = query.copyWith(
      status: 'Responded',
      response: trimmedResponse,
      respondedAt: DateTime.now(),
      respondedBy: _currentUserName(),
    );

    _recordEvent(
      query.projectId,
      'Query response recorded',
      query.subject,
      entityId: query.id,
    );
    notifyListeners();
  }

  ProjectRole? _nextLowerProjectRole() {
    final role = activeProjectRole;
    if (role == null && _selectedProject?.type == ProjectType.private) {
      return switch (_selectedRole) {
        UserRole.builder => ProjectRole.planningEngineer,
        UserRole.engineer => ProjectRole.contractor,
        UserRole.viewer => ProjectRole.builder,
        _ => null,
      };
    }
    return switch (role) {
      ProjectRole.executiveEngineer => ProjectRole.deputyEngineer,
      ProjectRole.deputyEngineer => ProjectRole.juniorEngineer,
      ProjectRole.juniorEngineer => ProjectRole.governmentContractor,
      ProjectRole.governmentContractor => ProjectRole.teamEngineer,
      ProjectRole.teamEngineer => ProjectRole.subcontractor,
      ProjectRole.builder => ProjectRole.planningEngineer,
      ProjectRole.planningEngineer => ProjectRole.contractor,
      ProjectRole.engineer => ProjectRole.contractor,
      _ => null,
    };
  }

  void forwardQuery(String queryId) {
    final index = _queries.indexWhere((query) => query.id == queryId);
    if (index < 0) throw StateError('Query not found.');
    final query = _queries[index];
    final role = activeProjectRole;
    if (query.projectId != _selectedProject?.id ||
        query.response != null ||
        role == null ||
        role != query.recipientRole) {
      throw StateError(
        'Only the addressed project role can forward this query.',
      );
    }
    final recipient = query.recipientRole;
    final next = switch (recipient) {
      ProjectRole.executiveEngineer => ProjectRole.deputyEngineer,
      ProjectRole.deputyEngineer => ProjectRole.juniorEngineer,
      ProjectRole.juniorEngineer => ProjectRole.governmentContractor,
      ProjectRole.governmentContractor => ProjectRole.teamEngineer,
      ProjectRole.teamEngineer => ProjectRole.subcontractor,
      ProjectRole.builder => ProjectRole.planningEngineer,
      ProjectRole.planningEngineer => ProjectRole.contractor,
      ProjectRole.engineer => ProjectRole.contractor,
      _ => null,
    };
    if (next == null) {
      throw StateError('This query has reached the lowest project role.');
    }
    _queries[index] = query.copyWith(
      recipientRole: next,
      forwardedFrom: _currentUserName(),
      forwardingHistory: [
        ...query.forwardingHistory,
        '${_currentUserName()} → ${next.label}',
      ],
      status: 'Forwarded',
    );
    _recordEvent(
      query.projectId,
      'Query forwarded',
      '${query.subject} → ${next.label}',
      entityId: query.id,
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Report workflow actions
  // ---------------------------------------------------------------------------

  void approveReport(String reportId) {
    final report = getReport(reportId);
    if (report == null || report.status != ReportStatus.engineerReview) return;
    final project = allProjects
        .where((item) => item.id == report.projectId)
        .firstOrNull;
    if (project?.type == ProjectType.government) {
      final stage = report.reviewStage;
      if (stage == null ||
          _projectRoles['${report.projectId}:${currentUserId ?? ''}'] !=
              stage) {
        return;
      }
      final next = switch (stage) {
        ProjectRole.teamEngineer => ProjectRole.governmentContractor,
        ProjectRole.governmentContractor => ProjectRole.juniorEngineer,
        ProjectRole.juniorEngineer => ProjectRole.deputyEngineer,
        ProjectRole.deputyEngineer => ProjectRole.executiveEngineer,
        _ => null,
      };
      _updateReport(
        reportId,
        (current) => _replaceReport(
          current,
          status: next == null
              ? ReportStatus.readyToPublish
              : ReportStatus.engineerReview,
          reviewStage: next ?? stage,
          clearFeedback: true,
          clearDeclineReason: true,
        ),
      );
      return;
    }
    if (!_canReview(reportId, UserRole.engineer, ReportStatus.engineerReview)) {
      return;
    }
    _updateReport(
      reportId,
      (current) => _replaceReport(
        current,
        status: ReportStatus.builderReview,
        clearFeedback: true,
        clearDeclineReason: true,
      ),
    );
  }

  void declineReport(String reportId, {String? reason}) {
    final report = getReport(reportId);
    if (report == null ||
        report.status != ReportStatus.engineerReview ||
        _nullableTrim(reason) == null) {
      return;
    }
    final project = allProjects
        .where((item) => item.id == report.projectId)
        .firstOrNull;
    final role = project == null
        ? null
        : _projectRoles['${report.projectId}:${currentUserId ?? ''}'];
    if (project?.type == ProjectType.government && role != report.reviewStage) {
      return;
    }
    if (project?.type != ProjectType.government &&
        _selectedRole != UserRole.engineer) {
      return;
    }
    _updateReport(
      reportId,
      (current) => _replaceReport(
        current,
        status: ReportStatus.contractorRevision,
        clearFeedback: true,
        declineReason: _nullableTrim(reason),
        setDeclineReason: true,
      ),
    );
  }

  void builderApproveReport(String reportId) {
    if (!_canReview(reportId, UserRole.builder, ReportStatus.builderReview)) {
      return;
    }
    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        status: ReportStatus.readyToPublish,
        clearFeedback: true,
        clearDeclineReason: true,
      ),
    );
  }

  void builderDeclineReport(String reportId, {String? reason}) {
    if (!_canReview(reportId, UserRole.builder, ReportStatus.builderReview) ||
        _nullableTrim(reason) == null) {
      return;
    }
    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        status: ReportStatus.engineerRevision,
        clearFeedback: true,
        declineReason: _nullableTrim(reason),
        setDeclineReason: true,
      ),
    );
  }

  /// Returns a builder-declined report to the builder after engineer revision.
  void resubmitEngineerReport(String reportId, {required String revisionNote}) {
    final note = _nullableTrim(revisionNote);
    if (!_canReview(
          reportId,
          UserRole.engineer,
          ReportStatus.engineerRevision,
        ) ||
        note == null) {
      return;
    }
    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        status: ReportStatus.builderReview,
        feedback: note,
        setFeedback: true,
        clearDeclineReason: true,
      ),
    );
  }

  void publishReport(String reportId) {
    final report = getReport(reportId);
    final project = report == null
        ? null
        : allProjects.where((item) => item.id == report.projectId).firstOrNull;
    final authorized = project?.type == ProjectType.government
        ? report?.reviewStage == ProjectRole.executiveEngineer &&
              _projectRoles['${report?.projectId}:${currentUserId ?? ''}'] ==
                  ProjectRole.executiveEngineer
        : _canReview(reportId, UserRole.builder, ReportStatus.readyToPublish);
    if (!authorized || report?.status != ReportStatus.readyToPublish) return;
    final publishedAt = DateTime.now();

    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        status: ReportStatus.published,
        clearFeedback: true,
        clearDeclineReason: true,
        clearWithdrawalReason: true,
        clearWithdrawnBy: true,
        publishedAt: publishedAt,
        setPublishedAt: true,
      ),
    );
    if (report?.taskComplete == true && report?.taskId != null) {
      final taskIndex = _tasks.indexWhere((task) => task.id == report!.taskId);
      if (taskIndex >= 0) {
        _tasks[taskIndex] = _tasks[taskIndex].copyWith(
          progress: 100,
          status: ProjectTaskStatus.complete,
        );
        _recordEvent(
          report!.projectId,
          'Published task progress updated',
          '${_tasks[taskIndex].name} marked complete from published evidence.',
          entityId: report.id,
        );
        notifyListeners();
      }
    }
  }

  void republishReport(String reportId) {
    if (!_canReview(reportId, UserRole.builder, ReportStatus.withdrawn)) return;
    final republishedAt = DateTime.now();

    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        status: ReportStatus.published,
        publishedAt: report.publishedAt ?? republishedAt,
        setPublishedAt: true,
        republishedAt: republishedAt,
        setRepublishedAt: true,
      ),
    );
  }

  void withdrawReport(String reportId, {String? reason}) {
    final withdrawalReason = _nullableTrim(reason);
    if (!_canReview(reportId, UserRole.builder, ReportStatus.published) ||
        withdrawalReason == null) {
      return;
    }

    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        status: ReportStatus.withdrawn,
        withdrawnBy: _currentUserName(),
        setWithdrawnBy: true,
        withdrawalReason: withdrawalReason,
        setWithdrawalReason: true,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Contractor report revision / evidence update
  // ---------------------------------------------------------------------------

  /// Resubmits an existing contractor report after revision.
  ///
  /// This preserves the existing report information while replacing the
  /// editable contractor fields and evidence photos.
  ///
  /// The report returns to Engineer Review after a successful resubmission.
  void resubmitReport(
    String reportId, {
    String? title,
    String? content,
    String? location,
    String? description,
    List<ReportPhoto>? photos,
  }) {
    final report = getReport(reportId);

    if (report == null) {
      return;
    }

    if (_selectedRole != UserRole.contractor) {
      return;
    }

    if (report.status != ReportStatus.contractorRevision ||
        report.authorId != currentUserId) {
      return;
    }

    final nextTitle = title?.trim();
    final nextContent = content?.trim();
    final nextLocation = location?.trim();
    final nextDescription = description?.trim();

    _updateReport(
      reportId,
      (currentReport) => Report(
        id: currentReport.id,
        projectId: currentReport.projectId,
        title: nextTitle == null || nextTitle.isEmpty
            ? currentReport.title
            : nextTitle,
        content: nextContent == null || nextContent.isEmpty
            ? currentReport.content
            : nextContent,
        status: ReportStatus.engineerReview,
        authorId: currentReport.authorId,
        createdAt: currentReport.createdAt,
        location: nextLocation == null || nextLocation.isEmpty
            ? currentReport.location
            : nextLocation,
        description: nextDescription == null || nextDescription.isEmpty
            ? currentReport.description
            : nextDescription,
        submittedBy: currentReport.submittedBy.isEmpty
            ? _currentUserName()
            : currentReport.submittedBy,
        submittedAt: DateTime.now(),
        photos: photos ?? currentReport.photos,
        feedback: null,
        declineReason: null,
        withdrawnBy: currentReport.withdrawnBy,
        withdrawalReason: currentReport.withdrawalReason,
        publishedAt: currentReport.publishedAt,
        republishedAt: currentReport.republishedAt,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Report feedback
  // ---------------------------------------------------------------------------

  void setReportFeedback(String reportId, String feedback) {
    final report = getReport(reportId);
    if (report == null ||
        !((_selectedRole == UserRole.engineer &&
                report.status == ReportStatus.engineerReview) ||
            (_selectedRole == UserRole.builder &&
                report.status == ReportStatus.builderReview))) {
      return;
    }
    final value = feedback.trim();

    _updateReport(
      reportId,
      (report) => _replaceReport(
        report,
        feedback: value.isEmpty ? null : value,
        setFeedback: true,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Report helpers
  // ---------------------------------------------------------------------------

  bool _canReview(String reportId, UserRole role, ReportStatus status) =>
      selectedRole == role && getReport(reportId)?.status == status;

  Report _replaceReport(
    Report report, {
    ReportStatus? status,
    ProjectRole? reviewStage,

    String? feedback,
    bool setFeedback = false,
    bool clearFeedback = false,

    String? declineReason,
    bool setDeclineReason = false,
    bool clearDeclineReason = false,

    String? withdrawnBy,
    bool setWithdrawnBy = false,
    bool clearWithdrawnBy = false,

    String? withdrawalReason,
    bool setWithdrawalReason = false,
    bool clearWithdrawalReason = false,

    DateTime? publishedAt,
    bool setPublishedAt = false,
    bool clearPublishedAt = false,

    DateTime? republishedAt,
    bool setRepublishedAt = false,
    bool clearRepublishedAt = false,
  }) {
    final resolvedFeedback = clearFeedback
        ? null
        : setFeedback
        ? feedback
        : report.feedback;

    final resolvedDeclineReason = clearDeclineReason
        ? null
        : setDeclineReason
        ? declineReason
        : report.declineReason;

    final resolvedWithdrawnBy = clearWithdrawnBy
        ? null
        : setWithdrawnBy
        ? withdrawnBy
        : report.withdrawnBy;

    final resolvedWithdrawalReason = clearWithdrawalReason
        ? null
        : setWithdrawalReason
        ? withdrawalReason
        : report.withdrawalReason;

    final resolvedPublishedAt = clearPublishedAt
        ? null
        : setPublishedAt
        ? publishedAt
        : report.publishedAt;

    final resolvedRepublishedAt = clearRepublishedAt
        ? null
        : setRepublishedAt
        ? republishedAt
        : report.republishedAt;

    return Report(
      id: report.id,
      projectId: report.projectId,
      title: report.title,
      content: report.content,
      status: status ?? report.status,
      reviewStage: reviewStage ?? report.reviewStage,
      taskId: report.taskId,
      taskComplete: report.taskComplete,
      voiceNotePath: report.voiceNotePath,
      authorId: report.authorId,
      createdAt: report.createdAt,
      location: report.location,
      description: report.description,
      submittedBy: report.submittedBy,
      submittedAt: report.submittedAt,
      photos: report.photos,
      feedback: resolvedFeedback,
      declineReason: resolvedDeclineReason,
      withdrawnBy: resolvedWithdrawnBy,
      withdrawalReason: resolvedWithdrawalReason,
      publishedAt: resolvedPublishedAt,
      republishedAt: resolvedRepublishedAt,
    );
  }

  void _updateReport(String reportId, Report Function(Report report) update) {
    final index = _reports.indexWhere((report) => report.id == reportId);

    if (index == -1) return;

    _reports[index] = update(_reports[index]);
    _recordEvent(
      _reports[index].projectId,
      'Report workflow updated',
      '${_reports[index].title}: ${_reports[index].status.name}.',
      entityId: reportId,
    );
    notifyListeners();
  }

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();

    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }

    return trimmed;
  }

  String _currentUserName() {
    final account = _registeredUsers
        .where((user) => user.id == currentUserId)
        .firstOrNull;
    if (account != null) return account.name;
    return switch (_selectedRole) {
      UserRole.builder => 'John Builder',
      UserRole.engineer => 'Alice Engineer',
      UserRole.contractor => 'Charlie Contractor',
      UserRole.projectManager => 'Bob Manager',
      UserRole.viewer => 'David Viewer',
      null => 'ManageMySite',
    };
  }
}
