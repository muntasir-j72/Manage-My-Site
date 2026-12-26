import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/project.dart';
import '../../models/project_task.dart';
import '../../models/report.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';

class PlanningScreen extends StatelessWidget {
  const PlanningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final role = appState.selectedRole;
    final project = appState.selectedProject;

    final projects = _projectsForRole(appState, role);
    final activeProject =
        project ?? (projects.isNotEmpty ? projects.first : null);

    final reports = activeProject == null
        ? <Report>[]
        : appState.reportsForProject(activeProject.id);

    final visibleReports = role == UserRole.viewer
        ? reports
              .where((report) => report.status == ReportStatus.published)
              .toList()
        : reports;

    return Scaffold(
      backgroundColor: MMSColors.background,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          children: [
            _buildHeader(context, role, activeProject),
            const SizedBox(height: 20),
            _buildProjectSelector(context, appState, projects, activeProject),
            const SizedBox(height: 20),
            _buildSummary(context, role, visibleReports),
            const SizedBox(height: 24),
            _buildMilestones(context, role, visibleReports),
            const SizedBox(height: 24),
            _buildWorkView(context, role, activeProject, visibleReports),
            if (activeProject != null) ...[
              const SizedBox(height: 24),
              _buildSubmissionSchedule(context, appState, activeProject),
              const SizedBox(height: 20),
              _plannedMilestones(context, appState, activeProject),
              const SizedBox(height: 20),
              _buildTaskPlan(context, appState, activeProject),
            ],
            if (role == UserRole.viewer) ...[
              const SizedBox(height: 24),
              _buildViewerTimeline(context, visibleReports),
            ],
          ],
        ),
      ),
      floatingActionButton: activeProject != null && appState.canManagePlan
          ? FloatingActionButton.extended(
              onPressed: () => _createTask(context, appState, activeProject),
              icon: const Icon(Icons.add_task),
              label: const Text('Add task'),
            )
          : null,
    );
  }

  List<Project> _projectsForRole(AppState appState, UserRole? role) => appState
      .allProjects
      .where((project) => appState.canAccessProject(project.id))
      .toList();

  Widget _plannedMilestones(
    BuildContext context,
    AppState state,
    Project project,
  ) {
    final milestones = state.milestonesFor(project.id);
    final progress = state.publishedProjectProgress(project.id);
    final canEdit = state.canManagePlan && state.canAccessProject(project.id);
    return _SectionCard(
      title: 'Milestone schedule',
      icon: Icons.flag_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            progress == null
                ? 'Published progress unavailable'
                : 'Published progress: ${progress.toStringAsFixed(0)}%',
          ),
          if (milestones.isEmpty) const Text('No milestones scheduled.'),
          for (final (index, milestone) in milestones.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(milestone.title),
              subtitle: Text(
                '${_shortDate(milestone.date)} • ${milestone.complete ? 'Complete' : 'Planned'}',
              ),
              onTap: canEdit
                  ? () => _editMilestone(context, state, project, index)
                  : null,
            ),
          if (canEdit)
            TextButton.icon(
              onPressed: () => _editMilestone(context, state, project),
              icon: const Icon(Icons.add),
              label: const Text('Add milestone'),
            ),
        ],
      ),
    );
  }

  Future<void> _editMilestone(
    BuildContext context,
    AppState state,
    Project project, [
    int? index,
  ]) async {
    final old = index == null ? null : state.milestonesFor(project.id)[index];
    var title = old?.title ?? '';
    var date = old?.date ?? DateTime.now();
    var complete = old?.complete ?? false;
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(index == null ? 'Add milestone' : 'Edit milestone'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: title,
                  decoration: const InputDecoration(
                    labelText: 'Milestone name',
                  ),
                  onChanged: (value) => refresh(() => title = value),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (value != null && context.mounted) {
                      refresh(() => date = value);
                    }
                  },
                  child: Text('Target: ${_shortDate(date)}'),
                ),
                CheckboxListTile(
                  title: const Text('Complete'),
                  value: complete,
                  onChanged: (value) =>
                      refresh(() => complete = value ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: title.trim().isEmpty
                  ? null
                  : () {
                      state.saveMilestone(
                        project.id,
                        index: index,
                        title: title,
                        date: date,
                        complete: complete,
                      );
                      Navigator.pop(dialog);
                    },
              child: const Text('Save milestone'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionSchedule(
    BuildContext context,
    AppState appState,
    Project project,
  ) {
    final interval = project.submissionIntervalDays;
    final reports =
        appState.siteReports
            .where((report) => report.projectId == project.id)
            .toList()
          ..sort((a, b) => b.capturedAt.compareTo(a.capturedAt));
    final lastSubmission = reports.isNotEmpty
        ? reports.first.capturedAt
        : project.createdAt;
    final due = interval == null || lastSubmission == null
        ? null
        : lastSubmission.add(Duration(days: interval));
    final overdue = due != null && due.isBefore(DateTime.now());
    final scheduleText = interval == null
        ? 'No submission cadence is configured for this project.'
        : 'Every $interval days • ${due == null ? 'next due date unavailable' : 'next due ${_shortDate(due)}'}${overdue ? ' • overdue' : ''}\nSchedule and reminder are local demo calculations.';
    return _SectionCard(
      title: 'Scheduled progress submission',
      icon: Icons.event_repeat_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                overdue ? Icons.warning_amber : Icons.schedule_outlined,
                color: overdue ? MMSColors.warning : MMSColors.navy,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  scheduleText,
                  style: const TextStyle(
                    color: MMSColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (appState.selectedRole == UserRole.projectManager)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  appState.issueReminder(project.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Reminder recorded in local project activity.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Record progress reminder'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTaskPlan(
    BuildContext context,
    AppState appState,
    Project project,
  ) {
    final allTasks = appState.tasksForProject(project.id);
    final publishedTaskIds = appState
        .reportsForProject(project.id)
        .where(
          (report) =>
              report.status == ReportStatus.published && report.taskId != null,
        )
        .map((report) => report.taskId)
        .toSet();
    final tasks = appState.selectedRole == UserRole.viewer
        ? allTasks.where((task) => publishedTaskIds.contains(task.id)).toList()
        : allTasks;
    final rangeStart = tasks.isEmpty
        ? DateTime.now()
        : tasks
              .map(
                (task) => task.baselineStart.isBefore(task.currentStart)
                    ? task.baselineStart
                    : task.currentStart,
              )
              .reduce((a, b) => a.isBefore(b) ? a : b);
    final rangeFinish = tasks.isEmpty
        ? rangeStart
        : tasks
              .map(
                (task) => task.baselineFinish.isAfter(task.currentFinish)
                    ? task.baselineFinish
                    : task.currentFinish,
              )
              .reduce((a, b) => a.isAfter(b) ? a : b);
    return _SectionCard(
      title: 'WBS and Gantt plan',
      icon: Icons.account_tree_outlined,
      child: tasks.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'No tasks are planned yet. Add WBS tasks with baseline and current dates to establish the project schedule.',
              ),
            )
          : Column(
              children: [
                for (final task in tasks) ...[
                  _TaskPlanTile(
                    task: task,
                    rangeStart: rangeStart,
                    rangeFinish: rangeFinish,
                    canUpdate: appState.canManagePlan,
                    onReschedule: () =>
                        _rescheduleTask(context, appState, task),
                    onProgress: (status) => appState.updateTaskProgress(
                      task.id,
                      progress: status == ProjectTaskStatus.complete
                          ? 100
                          : status == ProjectTaskStatus.inProgress
                          ? 50
                          : task.progress,
                      status: status,
                    ),
                  ),
                  if (appState.selectedRole != UserRole.viewer &&
                      appState.scheduleWarnings(task).isNotEmpty)
                    Text(
                      'Check ${task.wbsCode} predecessors: ${appState.scheduleWarnings(task).map((item) => item.wbsCode).join(', ')}',
                    ),
                ],
              ],
            ),
    );
  }

  Future<void> _rescheduleTask(
    BuildContext context,
    AppState appState,
    ProjectTask task,
  ) async {
    var start = task.currentStart;
    var finish = task.currentFinish;
    final dependencies = task.predecessorIds.toSet();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Update current schedule'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  onPressed: () async {
                    final value = await showDatePicker(
                      context: context,
                      initialDate: start,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (value != null) {
                      setState(() {
                        start = value;
                        if (finish.isBefore(start)) finish = start;
                      });
                    }
                  },
                  child: Text('Current start: ${_shortDate(start)}'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final value = await showDatePicker(
                      context: context,
                      initialDate: finish,
                      firstDate: start,
                      lastDate: DateTime(2100),
                    );
                    if (value != null) setState(() => finish = value);
                  },
                  child: Text('Current finish: ${_shortDate(finish)}'),
                ),
                for (final candidate in appState.tasksForProject(
                  task.projectId,
                ))
                  if (candidate.id != task.id)
                    CheckboxListTile(
                      title: Text(
                        'Depends on ${candidate.wbsCode} • ${candidate.name}',
                      ),
                      value: dependencies.contains(candidate.id),
                      onChanged: (checked) => setState(() {
                        if (checked == true) {
                          dependencies.add(candidate.id);
                        } else {
                          dependencies.remove(candidate.id);
                        }
                      }),
                    ),
                const Text('Baseline dates remain recorded for comparison.'),
                if (error != null) Text(error!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  appState.rescheduleTask(
                    task.id,
                    start: start,
                    finish: finish,
                    predecessorIds: dependencies.toList(),
                  );
                  Navigator.pop(dialogContext);
                } on ArgumentError catch (failure) {
                  setState(() => error = failure.message.toString());
                } on StateError catch (failure) {
                  setState(() => error = failure.message);
                }
              },
              child: const Text('Save dates'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createTask(
    BuildContext context,
    AppState appState,
    Project project,
  ) async {
    final code = TextEditingController();
    final name = TextEditingController();
    DateTime start = DateTime.now();
    DateTime finish = start.add(const Duration(days: 7));
    final predecessorIds = <String>{};
    var role = projectRolesFor(project.type).firstWhere(
      (r) => r.category == RegistrationCategory.engineer,
      orElse: () => projectRolesFor(project.type).first,
    );
    final form = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Add planned task'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: code,
                    decoration: const InputDecoration(
                      labelText: 'WBS code',
                      hintText: '1.1',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter a WBS code'
                        : null,
                  ),
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Task'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter a task name'
                        : null,
                  ),
                  DropdownButtonFormField<ProjectRole>(
                    initialValue: role,
                    decoration: const InputDecoration(
                      labelText: 'Responsible role',
                    ),
                    items: projectRolesFor(project.type)
                        .map(
                          (r) =>
                              DropdownMenuItem(value: r, child: Text(r.label)),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => role = v);
                    },
                  ),
                  for (final task in appState.tasksForProject(project.id))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Depends on ${task.wbsCode} • ${task.name}'),
                      value: predecessorIds.contains(task.id),
                      onChanged: (checked) => setState(() {
                        if (checked == true) {
                          predecessorIds.add(task.id);
                        } else {
                          predecessorIds.remove(task.id);
                        }
                      }),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: start,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setState(() {
                                start = picked;
                                if (finish.isBefore(start)) finish = start;
                              });
                            }
                          },
                          child: Text('Start: ${_shortDate(start)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: finish,
                              firstDate: start,
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) setState(() => finish = picked);
                          },
                          child: Text('Finish: ${_shortDate(finish)}'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!(form.currentState?.validate() ?? false)) return;
                appState.addProjectTask(
                  projectId: project.id,
                  wbsCode: code.text,
                  name: name.text,
                  assigneeRole: role,
                  start: start,
                  finish: finish,
                  predecessorIds: predecessorIds.toList(),
                );
                Navigator.pop(dialogContext);
              },
              child: const Text('Save task'),
            ),
          ],
        ),
      ),
    );
    code.dispose();
    name.dispose();
  }

  static String _shortDate(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';

  Widget _buildHeader(BuildContext context, UserRole? role, Project? project) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          role == UserRole.viewer ? 'Project Overview' : 'Planning',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: MMSColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _subtitleForRole(role),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: MMSColors.textSecondary, height: 1.4),
        ),
        if (project != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: MMSColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${project.name} • ${project.location}',
                  style: const TextStyle(
                    color: MMSColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _subtitleForRole(UserRole? role) {
    switch (role) {
      case UserRole.builder:
        return 'Track project planning, delivery stages and upcoming work.';
      case UserRole.engineer:
        return 'Review engineering activities and project milestones.';
      case UserRole.projectManager:
        return 'Monitor project planning, delivery and report progress.';
      case UserRole.viewer:
        return 'View project planning and construction timeline information.';
      case UserRole.contractor:
        return 'View planning information relevant to your assigned work.';
      case null:
        return 'View project planning information.';
    }
  }

  Widget _buildProjectSelector(
    BuildContext context,
    AppState appState,
    List<Project> projects,
    Project? activeProject,
  ) {
    if (projects.length <= 1) {
      return _ProjectContextCard(project: activeProject);
    }

    return _SectionCard(
      title: 'Project',
      icon: Icons.business_outlined,
      child: DropdownButtonFormField<String>(
        initialValue: activeProject?.id,
        decoration: const InputDecoration(
          labelText: 'Active project',
          prefixIcon: Icon(Icons.folder_outlined),
        ),
        items: projects.map((project) {
          return DropdownMenuItem<String>(
            value: project.id,
            child: Text(project.name, overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        onChanged: (value) {
          if (value == null) return;

          final selected = projects.firstWhere(
            (project) => project.id == value,
          );

          appState.selectProject(selected);
        },
      ),
    );
  }

  Widget _buildSummary(
    BuildContext context,
    UserRole? role,
    List<Report> reports,
  ) {
    final summary = _summaryForRole(role, reports);

    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            title: 'Reports',
            value: summary.reports,
            icon: Icons.description_outlined,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryCard(
            title: 'In Progress',
            value: summary.inProgress,
            icon: Icons.timelapse_outlined,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryCard(
            title: 'Published',
            value: summary.published,
            icon: Icons.check_circle_outline,
          ),
        ),
      ],
    );
  }

  _PlanningSummary _summaryForRole(UserRole? role, List<Report> reports) {
    final published = reports
        .where((report) => report.status == ReportStatus.published)
        .length;

    final inProgress = reports
        .where(
          (report) =>
              report.status == ReportStatus.engineerReview ||
              report.status == ReportStatus.builderReview ||
              report.status == ReportStatus.contractorRevision ||
              report.status == ReportStatus.engineerRevision ||
              report.status == ReportStatus.readyToPublish,
        )
        .length;

    return _PlanningSummary(
      reports: reports.length.toString(),
      inProgress: inProgress.toString(),
      published: published.toString(),
    );
  }

  Widget _buildMilestones(
    BuildContext context,
    UserRole? role,
    List<Report> reports,
  ) {
    final milestones = _milestonesForRole(role, reports);

    return _SectionCard(
      title: 'Project Milestones',
      icon: Icons.flag_outlined,
      child: Column(
        children: [
          for (var i = 0; i < milestones.length; i++)
            _MilestoneTile(
              milestone: milestones[i],
              isLast: i == milestones.length - 1,
            ),
        ],
      ),
    );
  }

  List<_Milestone> _milestonesForRole(UserRole? role, List<Report> reports) {
    final hasReports = reports.isNotEmpty;

    final reviewCompleted = reports.any(
      (report) =>
          report.status == ReportStatus.builderReview ||
          report.status == ReportStatus.approved ||
          report.status == ReportStatus.readyToPublish ||
          report.status == ReportStatus.published,
    );

    final hasPublished = reports.any(
      (report) => report.status == ReportStatus.published,
    );

    return [
      _Milestone(
        title: 'Project Planning',
        date: 'Current project phase',
        status: hasReports
            ? _MilestoneStatus.complete
            : _MilestoneStatus.inProgress,
      ),
      _Milestone(
        title: role == UserRole.engineer
            ? 'Engineering Review'
            : 'Site Execution',
        date: reviewCompleted ? 'Activity recorded' : 'In progress',
        status: reviewCompleted
            ? _MilestoneStatus.complete
            : _MilestoneStatus.inProgress,
      ),
      _Milestone(
        title: 'Project Review',
        date: hasReports
            ? 'Reports moving through workflow'
            : 'Awaiting project activity',
        status: hasReports
            ? _MilestoneStatus.inProgress
            : _MilestoneStatus.upcoming,
      ),
      _Milestone(
        title: 'Published Updates',
        date: hasPublished ? 'Viewer updates available' : 'Upcoming',
        status: hasPublished
            ? _MilestoneStatus.complete
            : _MilestoneStatus.upcoming,
      ),
    ];
  }

  Widget _buildWorkView(
    BuildContext context,
    UserRole? role,
    Project? project,
    List<Report> reports,
  ) {
    final title = switch (role) {
      UserRole.builder => 'Builder Work View',
      UserRole.engineer => 'Engineering Work View',
      UserRole.contractor => 'Contractor Work View',
      UserRole.projectManager => 'Project Manager Work View',
      UserRole.viewer => 'Project Overview',
      null => 'Work View',
    };

    final currentPhase = _currentPhase(reports);
    final nextMilestone = _nextMilestone(reports);

    return _SectionCard(
      title: title,
      icon: Icons.view_timeline_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (project != null)
            Text(
              project.description,
              style: const TextStyle(
                color: MMSColors.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          const SizedBox(height: 16),
          _WorkItem(
            title: 'Current project phase',
            status: currentPhase,
            icon: Icons.play_circle_outline,
          ),
          const SizedBox(height: 10),
          _WorkItem(
            title: 'Next milestone',
            status: nextMilestone,
            icon: Icons.flag_outlined,
          ),
          if (reports.isNotEmpty) ...[
            const SizedBox(height: 10),
            _WorkItem(
              title: 'Latest report activity',
              status: _latestReportStatus(reports),
              icon: Icons.description_outlined,
            ),
          ],
        ],
      ),
    );
  }

  String _currentPhase(List<Report> reports) {
    if (reports.any((report) => report.status == ReportStatus.published)) {
      return 'Site execution and updates';
    }

    if (reports.any(
      (report) =>
          report.status == ReportStatus.builderReview ||
          report.status == ReportStatus.readyToPublish,
    )) {
      return 'Project review';
    }

    if (reports.any(
      (report) =>
          report.status == ReportStatus.engineerReview ||
          report.status == ReportStatus.engineerRevision,
    )) {
      return 'Engineering review';
    }

    if (reports.any(
      (report) => report.status == ReportStatus.contractorRevision,
    )) {
      return 'Contractor revision';
    }

    return 'Project planning';
  }

  String _nextMilestone(List<Report> reports) {
    if (reports.any(
      (report) => report.status == ReportStatus.contractorRevision,
    )) {
      return 'Contractor resubmission';
    }

    if (reports.any((report) => report.status == ReportStatus.engineerReview)) {
      return 'Engineer review';
    }

    if (reports.any((report) => report.status == ReportStatus.builderReview)) {
      return 'Builder approval';
    }

    if (reports.any((report) => report.status == ReportStatus.readyToPublish)) {
      return 'Publish project update';
    }

    return 'Upcoming project activity';
  }

  String _latestReportStatus(List<Report> reports) {
    if (reports.isEmpty) return 'No report activity';

    final latest = [...reports]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return _statusLabel(latest.first.status);
  }

  String _statusLabel(ReportStatus status) {
    switch (status) {
      case ReportStatus.engineerReview:
        return 'Engineer review';
      case ReportStatus.builderReview:
        return 'Builder review';
      case ReportStatus.approved:
        return 'Approved';
      case ReportStatus.readyToPublish:
        return 'Ready to publish';
      case ReportStatus.published:
        return 'Published';
      case ReportStatus.withdrawn:
        return 'Withdrawn';
      case ReportStatus.contractorRevision:
        return 'Contractor revision';
      case ReportStatus.engineerRevision:
        return 'Engineer revision';
    }
  }

  Widget _buildViewerTimeline(BuildContext context, List<Report> reports) {
    final publishedReports =
        reports
            .where((report) => report.status == ReportStatus.published)
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return _SectionCard(
      title: 'Project Timeline',
      icon: Icons.timeline_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Published construction updates are shown below in project activity order.',
            style: TextStyle(
              color: MMSColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          if (publishedReports.isEmpty)
            const _EmptyPlanningState(
              icon: Icons.timeline_outlined,
              title: 'No published updates yet',
              description: 'Published construction updates will appear here when they are available.',
            )
          else
            Column(
              children: [
                for (var i = 0; i < publishedReports.length; i++)
                  _PublishedTimelineItem(
                    report: publishedReports[i],
                    isLast: i == publishedReports.length - 1,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PlanningSummary {
  final String reports;
  final String inProgress;
  final String published;

  const _PlanningSummary({
    required this.reports,
    required this.inProgress,
    required this.published,
  });
}

class _ProjectContextCard extends StatelessWidget {
  const _ProjectContextCard({required this.project});

  final Project? project;

  @override
  Widget build(BuildContext context) {
    if (project == null) {
      return const _EmptyPlanningState(
        icon: Icons.folder_off_outlined,
        title: 'No project selected',
        description: 'Select a project to view its planning information.',
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MMSColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MMSColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: MMSColors.ice,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.business_outlined,
              color: MMSColors.navy,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ACTIVE PROJECT',
                  style: TextStyle(
                    color: MMSColors.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  project!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: MMSColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  project!.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: MMSColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      height: 112,
      decoration: BoxDecoration(
        color: MMSColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MMSColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: MMSColors.navy),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: MMSColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: MMSColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskPlanTile extends StatelessWidget {
  String _shortDate(DateTime value) =>
      '\${value.day}/\${value.month}/\${value.year}';
  const _TaskPlanTile({
    required this.task,
    required this.rangeStart,
    required this.rangeFinish,
    required this.canUpdate,
    required this.onProgress,
    required this.onReschedule,
  });
  final ProjectTask task;
  final DateTime rangeStart;
  final DateTime rangeFinish;
  final bool canUpdate;
  final ValueChanged<ProjectTaskStatus> onProgress;
  final VoidCallback onReschedule;
  @override
  Widget build(BuildContext context) {
    final percent = task.progress.clamp(0, 100).toDouble();
    final totalDays = rangeFinish.difference(rangeStart).inDays + 1;
    double left(DateTime value) =>
        (value.difference(rangeStart).inDays / totalDays)
            .clamp(0, 1)
            .toDouble();
    double width(DateTime start, DateTime end) =>
        ((end.difference(start).inDays + 1) / totalDays)
            .clamp(0.025, 1)
            .toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: MMSColors.ice,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  task.wbsCode,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (canUpdate)
                PopupMenuButton<String>(
                  tooltip: 'Task actions',
                  onSelected: (value) {
                    if (value == 'reschedule') {
                      onReschedule();
                    } else {
                      onProgress(
                        ProjectTaskStatus.values.firstWhere(
                          (status) => status.name == value,
                        ),
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'reschedule',
                      child: Text('Update current dates'),
                    ),
                    ...ProjectTaskStatus.values.map(
                      (status) => PopupMenuItem(
                        value: status.name,
                        child: Text('Set ${status.name}'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Text(
            'Assigned to ${task.assigneeRole.label} • ${task.status.name} • ${percent.toStringAsFixed(0)}%',
            style: const TextStyle(
              color: MMSColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    child: const SizedBox(
                      width: 54,
                      child: Text(
                        'Base',
                        style: TextStyle(
                          fontSize: 10,
                          color: MMSColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 56,
                    right: 0,
                    top: 3,
                    height: 7,
                    child: Stack(
                      children: [
                        Positioned(
                          left: left(task.baselineStart) * (box.maxWidth - 56),
                          width:
                              width(task.baselineStart, task.baselineFinish) *
                              (box.maxWidth - 56),
                          child: Container(
                            height: 7,
                            decoration: BoxDecoration(
                              color: MMSColors.border,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 17,
                    child: const SizedBox(
                      width: 54,
                      child: Text(
                        'Current',
                        style: TextStyle(
                          fontSize: 10,
                          color: MMSColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 56,
                    right: 0,
                    top: 20,
                    height: 8,
                    child: Stack(
                      children: [
                        Positioned(
                          left: left(task.currentStart) * (box.maxWidth - 56),
                          width:
                              width(task.currentStart, task.currentFinish) *
                              (box.maxWidth - 56),
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: task.status == ProjectTaskStatus.complete
                                  ? MMSColors.success
                                  : MMSColors.navy,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            'Current ${_shortDate(task.currentStart)}–${_shortDate(task.currentFinish)} • Baseline ${_shortDate(task.baselineStart)}–${_shortDate(task.baselineFinish)}${task.predecessorIds.isEmpty ? '' : ' • ${task.predecessorIds.length} predecessor'}',
            style: const TextStyle(
              color: MMSColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const Divider(height: 18),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MMSColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MMSColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: MMSColors.navy),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: MMSColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile({required this.milestone, required this.isLast});

  final _Milestone milestone;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = switch (milestone.status) {
      _MilestoneStatus.complete => MMSColors.success,
      _MilestoneStatus.inProgress => MMSColors.warning,
      _MilestoneStatus.upcoming => MMSColors.textSecondary,
    };

    final icon = switch (milestone.status) {
      _MilestoneStatus.complete => Icons.check_circle,
      _MilestoneStatus.inProgress => Icons.timelapse,
      _MilestoneStatus.upcoming => Icons.radio_button_unchecked,
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Icon(icon, size: 20, color: color),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: MMSColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    milestone.title,
                    style: const TextStyle(
                      color: MMSColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    milestone.date,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkItem extends StatelessWidget {
  const _WorkItem({
    required this.title,
    required this.status,
    required this.icon,
  });

  final String title;
  final String status;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MMSColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: MMSColors.navy, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: MMSColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              status,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MMSColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublishedTimelineItem extends StatelessWidget {
  const _PublishedTimelineItem({required this.report, required this.isLast});

  final Report report;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final date = report.publishedAt ?? report.createdAt;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                const Icon(
                  Icons.check_circle,
                  size: 19,
                  color: MMSColors.success,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: MMSColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    style: const TextStyle(
                      color: MMSColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(date),
                    style: const TextStyle(
                      color: MMSColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (report.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      report.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MMSColors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}

class _EmptyPlanningState extends StatelessWidget {
  const _EmptyPlanningState({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: MMSColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MMSColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: MMSColors.navy),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: MMSColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: MMSColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

enum _MilestoneStatus { complete, inProgress, upcoming }

class _Milestone {
  const _Milestone({
    required this.title,
    required this.date,
    required this.status,
  });

  final String title;
  final String date;
  final _MilestoneStatus status;
}
