import 'user.dart';

class Project {
  final String id;
  final String name;
  final String location;
  final String description;
  final ProjectType type;
  final String creatorId;
  final DateTime? createdAt;
  final int? submissionIntervalDays;
  final double? siteLatitude;
  final double? siteLongitude;
  final double? siteRadiusMeters;

  const Project({
    required this.id,
    required this.name,
    required this.location,
    required this.description,
    this.type = ProjectType.private,
    this.creatorId = '',
    this.createdAt,
    this.submissionIntervalDays,
    this.siteLatitude,
    this.siteLongitude,
    this.siteRadiusMeters,
  });
}
