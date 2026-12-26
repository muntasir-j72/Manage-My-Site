import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manage_my_site/models/user.dart';
import 'package:manage_my_site/screens/planning/planning_screen.dart';
import 'package:manage_my_site/screens/queries/queries_screen.dart';
import 'package:manage_my_site/screens/resources/resources_screen.dart';
import 'package:manage_my_site/services/storage_service.dart';
import 'package:manage_my_site/state/app_state.dart';
import 'package:provider/provider.dart';

class _MemoryStorage extends StorageService {
  const _MemoryStorage();
  @override
  Future<void> saveSession(UserRole role, {required bool rememberMe}) async {}
}

void main() {
  testWidgets('planning, resources and queries fit phone and tablet widths', (
    tester,
  ) async {
    final state = AppState(storageService: const _MemoryStorage());
    addTearDown(state.dispose);
    await state.registerDemoUser(
      name: 'Builder',
      email: 'layout@example.com',
      category: RegistrationCategory.builder,
    );
    final project = state.createProject(
      name: 'Layout project',
      location: 'Test',
      description: 'Layout test',
      type: ProjectType.private,
      submissionIntervalDays: 5,
    );
    state.addProjectTask(
      projectId: project.id,
      wbsCode: '1.1',
      name: 'Concrete foundation activity',
      assigneeRole: ProjectRole.builder,
      start: DateTime(2026, 1, 1),
      finish: DateTime(2026, 1, 10),
    );
    state.recordResource(
      projectId: project.id,
      name: 'Concrete',
      category: 'Materials',
      unit: 'm3',
      estimatedQuantity: 20,
      usedQuantity: 8,
      estimatedUnitCost: 100,
      actualUnitCost: 110,
    );

    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final width in [320.0, 390.0, 768.0]) {
      tester.view.physicalSize = Size(width, 850);
      for (final screen in const [
        PlanningScreen(),
        ResourcesScreen(),
        QueriesScreen(),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: MaterialApp(home: screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${screen.runtimeType} at $width px',
        );
      }
    }
  });
}
