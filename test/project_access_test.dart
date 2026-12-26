import 'package:flutter_test/flutter_test.dart';
import 'package:manage_my_site/models/user.dart';
import 'package:manage_my_site/models/site_report.dart';
import 'package:manage_my_site/models/project_task.dart';
import 'package:manage_my_site/models/report.dart';
import 'package:manage_my_site/services/storage_service.dart';
import 'package:manage_my_site/state/app_state.dart';

class _MemoryStorage extends StorageService {
  const _MemoryStorage();
  @override
  Future<void> saveSession(UserRole role, {required bool rememberMe}) async {}
  @override
  Future<void> saveSiteReports(List<SiteReport> reports) async {}
}

void main() {
  late AppState state;
  setUp(() => state = AppState(storageService: const _MemoryStorage()));
  tearDown(() => state.dispose());

  test('builder creates private project and invitation grants role only on acceptance', () async {
    await state.registerDemoUser(
      name: 'Ram Engineer',
      email: 'ram@example.com',
      category: RegistrationCategory.engineer,
    );
    final ramId = state.currentUserId!;
    await state.login(role: UserRole.builder, rememberMe: false);
    final project = state.createProject(
      name: 'Private Site',
      location: 'Pune',
      description: 'Demo',
      type: ProjectType.private,
    );
    expect(state.projectRoleFor(project.id), ProjectRole.builder);
    state.inviteUser(
      projectId: project.id,
      userId: ramId,
      projectRole: ProjectRole.planningEngineer,
    );
    expect(state.pendingInvitationIds, isEmpty);
    await state.login(
      role: UserRole.engineer,
      email: 'ram@example.com',
      rememberMe: false,
    );
    expect(state.pendingInvitationIds, contains('${project.id}:$ramId'));
    expect(state.projectRoleFor(project.id), isNull);
    state.acceptInvitation(project.id);
    expect(state.projectRoleFor(project.id), ProjectRole.planningEngineer);
    expect(state.pendingInvitationIds, isEmpty);
  });

  test('engineer creates government project as Executive Engineer', () async {
    await state.login(role: UserRole.engineer, rememberMe: false);
    final project = state.createProject(
      name: 'Road Works',
      location: 'Pune',
      description: 'Demo',
      type: ProjectType.government,
    );
    expect(project.type, ProjectType.government);
    expect(state.projectRoleFor(project.id), ProjectRole.executiveEngineer);
  });

  test('incompatible role and account category are rejected', () async {
    await state.login(role: UserRole.builder, rememberMe: false);
    final project = state.createProject(
      name: 'Private Site',
      location: 'Pune',
      description: 'Demo',
      type: ProjectType.private,
    );
    expect(
      () => state.inviteUser(
        projectId: project.id,
        userId: 'u3',
        projectRole: ProjectRole.planningEngineer,
      ),
      throwsStateError,
    );
  });

  test('task plan, resource estimates, and scheduled submissions are local project data', () async {
    await state.registerDemoUser(
      name: 'Project Builder',
      email: 'plan@example.com',
      category: RegistrationCategory.builder,
    );
    final project = state.createProject(
      name: 'Plan Demo',
      location: 'Pune',
      description: 'Demo',
      type: ProjectType.private,
      submissionIntervalDays: 7,
    );
    final task = state.addProjectTask(
      projectId: project.id,
      wbsCode: '1.1',
      name: 'Foundation',
      assigneeRole: ProjectRole.builder,
      start: DateTime(2026, 1, 1),
      finish: DateTime(2026, 1, 8),
    );
    state.updateTaskProgress(
      task.id,
      progress: 50,
      status: ProjectTaskStatus.inProgress,
    );
    state.rescheduleTask(
      task.id,
      start: DateTime(2026, 1, 2),
      finish: DateTime(2026, 1, 12),
    );
    expect(
      state.tasksForProject(project.id).single.baselineStart,
      DateTime(2026, 1, 1),
    );
    expect(
      state.tasksForProject(project.id).single.currentStart,
      DateTime(2026, 1, 2),
    );
    state.recordResource(
      projectId: project.id,
      name: 'Concrete',
      category: 'Materials',
      unit: 'm3',
      estimatedQuantity: 10,
      usedQuantity: 4,
      estimatedUnitCost: 100,
      actualUnitCost: 110,
    );
    expect(state.tasksForProject(project.id).single.progress, 50);
    expect(state.resourcesForProject(project.id).single.actualCost, 440);
    expect(project.submissionIntervalDays, 7);
    final followUp = state.addProjectTask(
      projectId: project.id,
      wbsCode: '1.2',
      name: 'Follow-up',
      assigneeRole: ProjectRole.builder,
      start: DateTime(2026, 1, 9),
      finish: DateTime(2026, 1, 13),
      predecessorIds: [task.id],
    );
    expect(state.scheduleWarnings(followUp).single.id, task.id);
    expect(
      () => state.rescheduleTask(
        task.id,
        start: task.currentStart,
        finish: task.currentFinish,
        predecessorIds: [followUp.id],
      ),
      throwsArgumentError,
    );
  });

  test(
    'captured site evidence links to a planned task and becomes reviewable',
    () async {
      await state.registerDemoUser(
        name: 'Owner',
        email: 'owner@example.com',
        category: RegistrationCategory.builder,
      );
      final ownerEmail = 'owner@example.com';
      final project = state.createProject(
        name: 'Site',
        location: 'Pune',
        description: 'Demo',
        type: ProjectType.private,
        siteLatitude: 18.5204,
        siteLongitude: 73.8567,
        siteRadiusMeters: 500,
      );
      final task = state.addProjectTask(
        projectId: project.id,
        wbsCode: '1',
        name: 'Foundation',
        assigneeRole: ProjectRole.contractor,
        start: DateTime.now(),
        finish: DateTime.now().add(const Duration(days: 3)),
      );
      await state.registerDemoUser(
        name: 'Field Contractor',
        email: 'field@example.com',
        category: RegistrationCategory.contractor,
      );
      final contractorId = state.currentUserId!;
      await state.login(
        role: UserRole.builder,
        email: ownerEmail,
        rememberMe: false,
      );
      state.inviteUser(
        projectId: project.id,
        userId: contractorId,
        projectRole: ProjectRole.contractor,
      );
      await state.login(
        role: UserRole.contractor,
        email: 'field@example.com',
        rememberMe: false,
      );
      state.acceptInvitation(project.id);
      state.selectProject(project);
      final captured = DateTime.now();
      await state.addSiteReport(
        SiteReport(
          id: 'site_linked',
          projectId: project.id,
          contractorId: contractorId,
          photoPath: '/before.jpg',
          afterPhotoPath: '/after.jpg',
          afterCapturedAt: captured.add(const Duration(minutes: 1)),
          latitude: 18.5205,
          longitude: 73.8568,
          capturedAt: captured,
          description: 'Foundation work complete',
          taskId: task.id,
        ),
      );
      final linked = state.getReport('evidence_site_linked');
      expect(linked, isNotNull);
      expect(linked!.taskId, task.id);
      expect(linked.status, ReportStatus.engineerReview);
      expect(
        () => state.addSiteReport(
          SiteReport(
            id: 'outside',
            projectId: project.id,
            contractorId: contractorId,
            photoPath: '/before.jpg',
            afterPhotoPath: '/after.jpg',
            afterCapturedAt: captured.add(const Duration(minutes: 1)),
            latitude: 19,
            longitude: 75,
            capturedAt: captured,
            description: 'Outside site',
          ),
        ),
        throwsStateError,
      );
    },
  );

  test('government evidence follows the sequential TE, GC, JE, DE and EE approval chain', () async {
    final accounts = <String, RegistrationCategory>{
      'ee@example.com': RegistrationCategory.engineer,
      'te@example.com': RegistrationCategory.engineer,
      'gc@example.com': RegistrationCategory.contractor,
      'je@example.com': RegistrationCategory.engineer,
      'de@example.com': RegistrationCategory.engineer,
      'sub@example.com': RegistrationCategory.contractor,
    };
    for (final entry in accounts.entries) {
      await state.registerDemoUser(
        name: entry.key.split('@').first,
        email: entry.key,
        category: entry.value,
      );
    }
    await state.login(
      role: UserRole.engineer,
      email: 'ee@example.com',
      rememberMe: false,
    );
    final project = state.createProject(
      name: 'Gov Works',
      location: 'Pune',
      description: 'Demo',
      type: ProjectType.government,
    );
    expect(state.publishedProjectProgress(project.id), isNull);
    state.saveMilestone(
      project.id,
      title: 'Road opening',
      date: DateTime(2026, 1, 15),
      complete: false,
    );
    state.saveMilestone(
      project.id,
      index: 0,
      title: 'Road opening',
      date: DateTime(2026, 1, 16),
      complete: true,
    );
    expect(state.milestonesFor(project.id).single.complete, isTrue);
    final govTask = state.addProjectTask(
      projectId: project.id,
      wbsCode: '1.1',
      name: 'Road section',
      assigneeRole: ProjectRole.subcontractor,
      start: DateTime(2026, 1, 1),
      finish: DateTime(2026, 1, 10),
    );
    for (final entry in accounts.entries.where(
      (item) => item.key != 'ee@example.com',
    )) {
      final category = entry.value;
      final projectRole = switch (entry.key) {
        'te@example.com' => ProjectRole.teamEngineer,
        'gc@example.com' => ProjectRole.governmentContractor,
        'je@example.com' => ProjectRole.juniorEngineer,
        'de@example.com' => ProjectRole.deputyEngineer,
        _ => ProjectRole.subcontractor,
      };
      final user = state.registeredUsers.firstWhere(
        (user) => user.email == entry.key,
      );
      expect(category, projectRole.category);
      state.inviteUser(
        projectId: project.id,
        userId: user.id,
        projectRole: projectRole,
      );
    }
    await state.login(
      role: UserRole.contractor,
      email: 'sub@example.com',
      rememberMe: false,
    );
    state.acceptInvitation(project.id);
    state.selectProject(project);
    final now = DateTime.now();
    await state.addSiteReport(
      SiteReport(
        id: 'gov_site',
        projectId: project.id,
        contractorId: state.currentUserId!,
        photoPath: '/before.jpg',
        afterPhotoPath: '/after.jpg',
        afterCapturedAt: now.add(const Duration(minutes: 1)),
        latitude: 18.5,
        longitude: 73.8,
        capturedAt: now,
        description: 'Road work update',
        taskId: govTask.id,
        taskComplete: true,
      ),
    );
    final reportId = 'evidence_gov_site';
    expect(state.publishedProjectProgress(project.id), 0);
    for (final entry in [
      ('te@example.com', UserRole.engineer, ProjectRole.teamEngineer),
      ('gc@example.com', UserRole.contractor, ProjectRole.governmentContractor),
      ('je@example.com', UserRole.engineer, ProjectRole.juniorEngineer),
      ('de@example.com', UserRole.engineer, ProjectRole.deputyEngineer),
    ]) {
      await state.login(role: entry.$2, email: entry.$1, rememberMe: false);
      state.acceptInvitation(project.id);
      state.selectProject(project);
      expect(state.projectRoleFor(project.id), entry.$3);
      state.approveReport(reportId);
      expect(state.getReport(reportId)!.status, ReportStatus.engineerReview);
    }
    await state.login(
      role: UserRole.engineer,
      email: 'ee@example.com',
      rememberMe: false,
    );
    state.selectProject(project);
    state.approveReport(reportId);
    expect(state.getReport(reportId)!.status, ReportStatus.readyToPublish);
    expect(state.publishedProjectProgress(project.id), 0);
    state.publishReport(reportId);
    expect(state.publishedProjectProgress(project.id), 100);
    expect(state.getReport(reportId)!.status, ReportStatus.published);
    expect(
      state.tasksForProject(project.id).single.status,
      ProjectTaskStatus.complete,
    );
  });

  test(
    'private clarification queries route and forward down the project chain',
    () async {
      await state.registerDemoUser(
        name: 'Builder Owner',
        email: 'owner-query@example.com',
        category: RegistrationCategory.builder,
      );
      final project = state.createProject(
        name: 'Query site',
        location: 'Pune',
        description: 'Demo',
        type: ProjectType.private,
      );
      await state.registerDemoUser(
        name: 'Planner',
        email: 'planner@example.com',
        category: RegistrationCategory.engineer,
      );
      final plannerId = state.currentUserId!;
      await state.registerDemoUser(
        name: 'Field Contractor',
        email: 'field-query@example.com',
        category: RegistrationCategory.contractor,
      );
      final contractorId = state.currentUserId!;
      await state.login(
        role: UserRole.builder,
        email: 'owner-query@example.com',
        rememberMe: false,
      );
      state.selectProject(project);
      state.inviteUser(
        projectId: project.id,
        userId: plannerId,
        projectRole: ProjectRole.planningEngineer,
      );
      state.inviteUser(
        projectId: project.id,
        userId: contractorId,
        projectRole: ProjectRole.contractor,
      );
      state.addQuery(
        subject: 'Clarify work quantities',
        message: 'Please confirm installed quantity.',
      );
      final queryId = state.queries.single.id;
      expect(state.queries.single.recipientRole, ProjectRole.planningEngineer);
      await state.login(
        role: UserRole.engineer,
        email: 'planner@example.com',
        rememberMe: false,
      );
      state.acceptInvitation(project.id);
      state.selectProject(project);
      expect(state.incomingQueries.map((query) => query.id), contains(queryId));
      state.forwardQuery(queryId);
      expect(state.getQuery(queryId)!.recipientRole, ProjectRole.contractor);
      expect(state.getQuery(queryId)!.forwardingHistory, hasLength(1));
      await state.login(
        role: UserRole.contractor,
        email: 'field-query@example.com',
        rememberMe: false,
      );
      state.acceptInvitation(project.id);
      state.selectProject(project);
      expect(state.incomingQueries.map((query) => query.id), contains(queryId));
    },
  );
}
