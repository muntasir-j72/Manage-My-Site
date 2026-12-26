import 'user.dart';

enum ProjectTaskStatus { planned, inProgress, submitted, complete, blocked }

class ProjectTask {
  const ProjectTask({
    required this.id,
    required this.projectId,
    required this.wbsCode,
    required this.name,
    required this.assigneeRole,
    required this.baselineStart,
    required this.baselineFinish,
    required this.currentStart,
    required this.currentFinish,
    this.predecessorIds = const [],
    this.progress = 0,
    this.status = ProjectTaskStatus.planned,
  });

  final String id;
  final String projectId;
  final String wbsCode;
  final String name;
  final ProjectRole assigneeRole;
  final DateTime baselineStart;
  final DateTime baselineFinish;
  final DateTime currentStart;
  final DateTime currentFinish;
  final List<String> predecessorIds;
  final double progress;
  final ProjectTaskStatus status;

  ProjectTask copyWith({
    String? name,
    ProjectRole? assigneeRole,
    DateTime? currentStart,
    DateTime? currentFinish,
    List<String>? predecessorIds,
    double? progress,
    ProjectTaskStatus? status,
  }) => ProjectTask(
    id: id,
    projectId: projectId,
    wbsCode: wbsCode,
    name: name ?? this.name,
    assigneeRole: assigneeRole ?? this.assigneeRole,
    baselineStart: baselineStart,
    baselineFinish: baselineFinish,
    currentStart: currentStart ?? this.currentStart,
    currentFinish: currentFinish ?? this.currentFinish,
    predecessorIds: predecessorIds ?? this.predecessorIds,
    progress: progress ?? this.progress,
    status: status ?? this.status,
  );
}
