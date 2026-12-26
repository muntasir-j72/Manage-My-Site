class ProjectResource {
  const ProjectResource({
    required this.id,
    required this.projectId,
    required this.name,
    required this.category,
    required this.unit,
    required this.estimatedQuantity,
    required this.usedQuantity,
    required this.estimatedUnitCost,
    required this.actualUnitCost,
    required this.updatedBy,
    required this.updatedAt,
    this.notes = '',
  });

  final String id;
  final String projectId;
  final String name;
  final String category;
  final String unit;
  final double estimatedQuantity;
  final double usedQuantity;
  final double estimatedUnitCost;
  final double actualUnitCost;
  final String updatedBy;
  final DateTime updatedAt;
  final String notes;

  double get estimatedCost => estimatedQuantity * estimatedUnitCost;
  double get actualCost => usedQuantity * actualUnitCost;
  double get costVariance => actualCost - estimatedCost;
}
