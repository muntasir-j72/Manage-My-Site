import 'package:flutter_test/flutter_test.dart';
import 'package:manage_my_site/models/report.dart';
import 'package:manage_my_site/models/user.dart';
import 'package:manage_my_site/services/storage_service.dart';
import 'package:manage_my_site/state/app_state.dart';

class _MemoryStorage extends StorageService {
  const _MemoryStorage();

  @override
  Future<void> saveSession(UserRole role, {required bool rememberMe}) async {}
}

void main() {
  late AppState state;

  setUp(() => state = AppState(storageService: const _MemoryStorage()));
  tearDown(() => state.dispose());

  Future<void> asRole(UserRole role) =>
      state.login(role: role, rememberMe: false);

  test('private approval requires the correct role and stage', () async {
    await asRole(UserRole.contractor);
    state.approveReport('r2');
    state.publishReport('r2');
    expect(state.getReport('r2')!.status, ReportStatus.engineerReview);

    await asRole(UserRole.engineer);
    state.approveReport('r2');
    expect(state.getReport('r2')!.status, ReportStatus.builderReview);
    state.builderApproveReport('r2');
    expect(state.getReport('r2')!.status, ReportStatus.builderReview);

    await asRole(UserRole.builder);
    state.publishReport('r2');
    expect(state.getReport('r2')!.status, ReportStatus.builderReview);
    state.builderApproveReport('r2');
    state.publishReport('r2');
    expect(state.getReport('r2')!.status, ReportStatus.published);
    expect(state.getReport('r2')!.publishedAt, isNotNull);
  });

  test(
    'declines require a reason and return to the preceding participant',
    () async {
      await asRole(UserRole.engineer);
      state.declineReport('r2', reason: '  ');
      expect(state.getReport('r2')!.status, ReportStatus.engineerReview);
      state.declineReport('r2', reason: 'Need clearer evidence');
      expect(state.getReport('r2')!.status, ReportStatus.contractorRevision);
      expect(state.getReport('r2')!.declineReason, 'Need clearer evidence');

      await asRole(UserRole.builder);
      state.builderDeclineReport('r3', reason: 'Please revise');
      expect(state.getReport('r3')!.status, ReportStatus.engineerRevision);
      await asRole(UserRole.contractor);
      state.resubmitReport('r3');
      expect(state.getReport('r3')!.status, ReportStatus.engineerRevision);
      await asRole(UserRole.engineer);
      state.resubmitEngineerReport('r3', revisionNote: '  ');
      expect(state.getReport('r3')!.status, ReportStatus.engineerRevision);
      state.resubmitEngineerReport('r3', revisionNote: 'Corrected report');
      expect(state.getReport('r3')!.status, ReportStatus.builderReview);
    },
  );

  test('only the submitting contractor can resubmit their revision', () async {
    await asRole(UserRole.engineer);
    state.declineReport('r2', reason: 'Needs correction');
    await asRole(UserRole.contractor);
    state.resubmitReport('r2');
    expect(state.getReport('r2')!.status, ReportStatus.contractorRevision);
    state.resubmitReport('r6', description: 'Supports corrected');
    expect(state.getReport('r6')!.status, ReportStatus.engineerReview);
    expect(state.getReport('r6')!.description, 'Supports corrected');
  });

  test('withdrawal requires builder, published state, and a reason', () async {
    await asRole(UserRole.engineer);
    state.withdrawReport('r5', reason: 'Correction');
    expect(state.getReport('r5')!.status, ReportStatus.published);
    await asRole(UserRole.builder);
    state.withdrawReport('r5', reason: ' ');
    expect(state.getReport('r5')!.status, ReportStatus.published);
    state.withdrawReport('r5', reason: 'Correction');
    expect(state.getReport('r5')!.status, ReportStatus.withdrawn);
    state.republishReport('r5');
    expect(state.getReport('r5')!.status, ReportStatus.published);
  });
}
