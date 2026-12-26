import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/project.dart';
import '../../models/project_resource.dart';
import '../../state/app_state.dart';

class ResourcesScreen extends StatelessWidget {
  const ResourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final project =
        state.selectedProject ??
        state.allProjects
            .where((project) => state.canAccessProject(project.id))
            .firstOrNull;
    final resources = project == null
        ? <ProjectResource>[]
        : state.resourcesForProject(project.id);
    final categories = ['All', ...resources.map((r) => r.category).toSet()];
    return _ResourcesBody(
      project: project,
      resources: resources,
      categories: categories,
      canEdit: state.canManageResources,
    );
  }
}

class _ResourcesBody extends StatefulWidget {
  const _ResourcesBody({
    required this.project,
    required this.resources,
    required this.categories,
    required this.canEdit,
  });
  final Project? project;
  final List<ProjectResource> resources;
  final List<String> categories;
  final bool canEdit;
  @override
  State<_ResourcesBody> createState() => _ResourcesBodyState();
}

class _ResourcesBodyState extends State<_ResourcesBody> {
  String category = 'All';
  @override
  Widget build(BuildContext context) {
    final filtered = category == 'All'
        ? widget.resources
        : widget.resources.where((r) => r.category == category).toList();
    final estimate = widget.resources.fold<double>(
      0,
      (total, r) => total + r.estimatedCost,
    );
    final actual = widget.resources.fold<double>(
      0,
      (total, r) => total + r.actualCost,
    );
    return Scaffold(
      backgroundColor: MMSColors.background,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
          children: [
            Text(
              'Resources and estimates',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: MMSColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.project == null
                  ? 'Select a project to manage manual resource usage.'
                  : '${widget.project!.name} • Manually maintained demo records',
              style: const TextStyle(
                color: MMSColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, box) {
                final width = (box.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _Metric(
                      width: width,
                      title: 'Estimate',
                      value: _money(estimate),
                      icon: Icons.request_quote_outlined,
                    ),
                    _Metric(
                      width: width,
                      title: 'Actual usage',
                      value: _money(actual),
                      icon: Icons.payments_outlined,
                    ),
                    _Metric(
                      width: width,
                      title: 'Variance',
                      value: _money(actual - estimate),
                      icon: Icons.compare_arrows_outlined,
                    ),
                    _Metric(
                      width: width,
                      title: 'Entries',
                      value: '${widget.resources.length}',
                      icon: Icons.inventory_2_outlined,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            if (widget.resources.isNotEmpty)
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: widget.categories
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(item),
                            selected: item == category,
                            onSelected: (_) => setState(() => category = item),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: MMSColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: MMSColors.border),
                ),
                child: const Text(
                  'No resource usage has been entered. Add a manual estimate and actual quantity to begin tracking variance.',
                ),
              ),
            ...filtered.map(
              (resource) => _ResourceCard(
                resource: resource,
                canEdit: widget.canEdit,
                onEdit: () => _editResource(context, resource),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: widget.canEdit && widget.project != null
          ? FloatingActionButton.extended(
              onPressed: () => _editResource(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Add usage'),
            )
          : null,
    );
  }

  Future<void> _editResource(
    BuildContext context,
    ProjectResource? existing,
  ) async {
    final project = widget.project;
    if (project == null) return;
    final name = TextEditingController(text: existing?.name ?? '');
    final unit = TextEditingController(text: existing?.unit ?? 'unit');
    final estimateQty = TextEditingController(
      text: existing?.estimatedQuantity.toString() ?? '',
    );
    final usedQty = TextEditingController(
      text: existing?.usedQuantity.toString() ?? '',
    );
    final estimateCost = TextEditingController(
      text: existing?.estimatedUnitCost.toString() ?? '',
    );
    final actualCost = TextEditingController(
      text: existing?.actualUnitCost.toString() ?? '',
    );
    final notes = TextEditingController(text: existing?.notes ?? '');
    var selectedCategory = existing?.category ?? 'Materials';
    final form = GlobalKey<FormState>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null
                        ? 'Record resource usage'
                        : 'Update resource usage',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Resource'),
                    validator: _required,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedCategory,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items:
                        const [
                              'Materials',
                              'Equipment',
                              'Labour',
                              'Safety',
                              'Other',
                            ]
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            )
                            .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => selectedCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: unit,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    validator: _required,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: estimateQty,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Estimated quantity',
                          ),
                          validator: _number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: usedQty,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Actual quantity used',
                          ),
                          validator: _number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: estimateCost,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Estimated unit cost',
                          ),
                          validator: _number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: actualCost,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Actual unit cost',
                          ),
                          validator: _number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: notes,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () {
                      if (!(form.currentState?.validate() ?? false)) return;
                      context.read<AppState>().recordResource(
                        projectId: project.id,
                        name: name.text,
                        category: selectedCategory,
                        unit: unit.text,
                        estimatedQuantity: double.parse(estimateQty.text),
                        usedQuantity: double.parse(usedQty.text),
                        estimatedUnitCost: double.parse(estimateCost.text),
                        actualUnitCost: double.parse(actualCost.text),
                        notes: notes.text,
                        resourceId: existing?.id,
                      );
                      Navigator.pop(sheet);
                    },
                    child: const Text('Save resource record'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final c in [
      name,
      unit,
      estimateQty,
      usedQty,
      estimateCost,
      actualCost,
      notes,
    ]) {
      c.dispose();
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
  String? _number(String? value) =>
      double.tryParse(value ?? '') == null || double.parse(value!) < 0
      ? 'Enter a valid amount'
      : null;
  String _money(double value) => '\$${value.toStringAsFixed(2)}';
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.width,
    required this.title,
    required this.value,
    required this.icon,
  });
  final double width;
  final String title;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: MMSColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: MMSColors.border),
    ),
    child: Row(
      children: [
        Icon(icon, color: MMSColors.navy),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              Text(
                title,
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

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.resource,
    required this.canEdit,
    required this.onEdit,
  });
  final ProjectResource resource;
  final bool canEdit;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.inventory_2_outlined)),
      title: Text(resource.name),
      subtitle: Text(
        '${resource.category} • ${resource.usedQuantity} ${resource.unit} of ${resource.estimatedQuantity} • updated by ${resource.updatedBy}',
      ),
      isThreeLine: true,
      trailing: canEdit
          ? IconButton(
              tooltip: 'Edit resource',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            )
          : Text(
              _money(resource.costVariance),
              style: TextStyle(
                color: resource.costVariance > 0
                    ? MMSColors.warning
                    : MMSColors.success,
              ),
            ),
    ),
  );
  String _money(double value) => '\$${value.toStringAsFixed(2)}';
}
