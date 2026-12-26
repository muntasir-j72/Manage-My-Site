import 'package:flutter_test/flutter_test.dart';
import 'package:manage_my_site/models/site_report.dart';
import 'package:manage_my_site/models/user.dart';
import 'package:manage_my_site/services/storage_service.dart';
import 'package:manage_my_site/state/app_state.dart';

class _MemoryStorage extends StorageService {
  _MemoryStorage();
  final saved = <SiteReport>[];
  bool failSave = false;

  @override
  Future<void> saveSession(UserRole role, {required bool rememberMe}) async {}

  @override
  Future<void> saveSiteReports(List<SiteReport> reports) async {
    if (failSave) throw Exception('disk full');
    saved
      ..clear()
      ..addAll(reports);
  }
}

void main() {
  late _MemoryStorage storage;
  late AppState state;
  final before = DateTime.utc(2026, 1, 1);

  SiteReport report({
    String projectId = 'p2',
    String? after = 'after.jpg',
    String? description = 'Work',
    DateTime? afterTime,
    double latitude = 18.5,
  }) => SiteReport(
    id: 'new',
    projectId: projectId,
    contractorId: 'u3',
    photoPath: 'before.jpg',
    afterPhotoPath: after,
    afterCapturedAt: afterTime ?? before.add(const Duration(hours: 1)),
    capturedAt: before,
    latitude: latitude,
    longitude: 73.8,
    description: description,
  );

  setUp(() async {
    storage = _MemoryStorage();
    state = AppState(storageService: storage);
    await state.login(role: UserRole.contractor, rememberMe: false);
  });
  tearDown(() => state.dispose());

  test(
    'requires both photos, chronological captures, description and valid GPS',
    () async {
      for (final invalid in [
        report(after: ''),
        report(description: ' '),
        report(afterTime: before.subtract(const Duration(seconds: 1))),
        report(latitude: 91),
        report(latitude: double.nan),
      ]) {
        await expectLater(state.addSiteReport(invalid), throwsStateError);
      }
      expect(state.siteReports, isEmpty);
      expect(storage.saved, isEmpty);
    },
  );

  test('rejects evidence from an unassigned project', () async {
    await expectLater(state.addSiteReport(report(projectId: 'p1')), throwsStateError);
    expect(storage.saved, isEmpty);
  });

  test('saves valid evidence and rolls back if local storage fails', () async {
    await state.addSiteReport(report());
    expect(storage.saved.single.afterPhotoPath, 'after.jpg');
    storage.failSave = true;
    await expectLater(state.addSiteReport(report()), throwsException);
    expect(state.siteReports, hasLength(1));
  });
}
