class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.projectId,
    required this.title,
    required this.detail,
    required this.actor,
    required this.createdAt,
    this.entityId,
  });
  final String id;
  final String projectId;
  final String title;
  final String detail;
  final String actor;
  final DateTime createdAt;
  final String? entityId;
}
