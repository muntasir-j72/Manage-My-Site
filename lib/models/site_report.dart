class SiteReport {
  final String id;
  final String projectId;
  final String contractorId;
  final String photoPath;

  /// After-work image. Null for site reports saved by older app versions.
  final String? afterPhotoPath;
  final DateTime? afterCapturedAt;
  final double latitude;
  final double longitude;
  final DateTime capturedAt;
  final String? description;
  final String status;
  final String? taskId;
  final bool taskComplete;
  final String? voiceNotePath;

  const SiteReport({
    required this.id,
    required this.projectId,
    required this.contractorId,
    required this.photoPath,
    this.afterPhotoPath,
    this.afterCapturedAt,
    required this.latitude,
    required this.longitude,
    required this.capturedAt,
    this.description,
    this.status = 'Submitted for review',
    this.taskId,
    this.taskComplete = false,
    this.voiceNotePath,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'projectId': projectId,
    'contractorId': contractorId,
    'photoPath': photoPath,
    'afterPhotoPath': afterPhotoPath,
    'afterCapturedAt': afterCapturedAt?.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'capturedAt': capturedAt.toIso8601String(),
    'description': description,
    'status': status,
    'taskId': taskId,
    'taskComplete': taskComplete,
    'voiceNotePath': voiceNotePath,
  };

  factory SiteReport.fromJson(Map<String, Object?> json) {
    final capturedAt = DateTime.tryParse(json['capturedAt'] as String? ?? '');
    final latitude = (json['latitude'] as num?)?.toDouble();
    final longitude = (json['longitude'] as num?)?.toDouble();

    if (capturedAt == null || latitude == null || longitude == null) {
      throw const FormatException('Invalid saved site report.');
    }

    return SiteReport(
      id: json['id'] as String,
      projectId: json['projectId'] as String,
      contractorId: json['contractorId'] as String,
      photoPath: json['photoPath'] as String,
      afterPhotoPath: json['afterPhotoPath'] as String?,
      afterCapturedAt: DateTime.tryParse(
        json['afterCapturedAt'] as String? ?? '',
      ),
      latitude: latitude,
      longitude: longitude,
      capturedAt: capturedAt,
      description: json['description'] as String?,
      status: json['status'] as String? ?? 'Submitted',
      taskId: json['taskId'] as String?,
      taskComplete: json['taskComplete'] as bool? ?? false,
      voiceNotePath: json['voiceNotePath'] as String?,
    );
  }
}
