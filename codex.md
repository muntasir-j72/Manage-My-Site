# ManageMySite codebase guide

Snapshot: 15 December 2026, after the local frontend workflow implementation in this working tree. Paths are relative to the repository root. The product and implementation status are described in `project-revised.md`; the original 103-page design reference is `/Users/muntasirjamadar/Downloads/Report.pdf`.

## Project overview

ManageMySite is a Flutter construction progress prototype. It has local demo experiences for private and government project types, project-specific role invitations, evidence capture, review, planning, resources, queries and activity. State is provided through `provider` and `ChangeNotifier` in `lib/state/app_state.dart`.

The separate React web demo lives in `react-web/`. The API, server and database remain to be integrated. New project, account, invitation, plan, resource, query, approval and activity data is local/in-memory and resets on restart. Site evidence is stored on the device. Client-side checks are useful for the demo but cannot secure multi-user production workflows.

## Start here

1. `pubspec.yaml` — Flutter dependencies and SDK constraints.
2. `lib/main.dart` → `lib/app/app.dart` — initialization, splash and Provider setup.
3. `lib/app/routes.dart` + `lib/data/navigation_data.dart` + `lib/screens/shell/app_shell.dart` — named routes, role navigation and shell.
4. `lib/state/app_state.dart` — session, project membership, invitations, task/resource state, queries, reports, site evidence and activity events.
5. `lib/data/mock_data.dart` and `lib/models/` — seeded demo data and typed records.
6. `test/` — current behavior, access-flow and responsive layout checks.

## Feature map

| Feature | Main files | Current behavior |
| --- | --- | --- |
| Identity and registration | `lib/screens/role_selection_screen.dart`, `lib/screens/login_screen.dart`, `lib/models/user.dart` | Demo login and common categories: engineer, contractor, project manager, builder, stakeholder and viewer. No server authentication. |
| Projects and membership | `lib/screens/projects/projects_screen.dart`, `lib/screens/team/team_screen.dart`, `lib/models/project.dart`, `lib/models/team_member.dart` | Local private/government project creation; compatible invited project roles; acceptance required; current project membership drives effective role. Builder creates private projects; Engineer creates government projects as Executive Engineer. |
| Planning and schedule | `lib/screens/planning/planning_screen.dart`, `lib/models/project_task.dart` | WBS-coded tasks, responsible project role, multiple predecessors, baseline/current dates, schedule comparison, manual progress/status and configurable submission cadence. |
| Field evidence | `lib/screens/reports/geo_tagged_report_screen.dart`, `lib/models/site_report.dart`, camera/location services | Before/after photos, description, GPS and optional planned-task link; locally saved evidence creates a reviewable report. Optional project-radius configuration is checked client-side. |
| Reports and approval | `lib/screens/reports/reports_screen.dart`, `lib/screens/reports/report_detail_screen.dart`, `lib/models/report.dart` | Private engineer → builder workflow and government sequential TE → GC → JE → DE → EE workflow. Rejections require reasons; publication and activity are local. |
| Queries | `lib/screens/queries/queries_screen.dart`, `ProjectQuery` in `lib/state/app_state.dart` | Routes to a lower project role and supports response or forwarding with local history. |
| Resources and estimates | `lib/screens/resources/resources_screen.dart`, `lib/models/project_resource.dart` | Authorized local manual estimate and usage entry/edit, including estimated/actual unit cost and variance. Not accounting. |
| Updates and local history | `lib/screens/activity_screen.dart`, `ActivityEvent` in `lib/models/activity_event.dart` | Local project activity feed for workflow, invitations, plan, resources and queries. Not push notifications or durable audit. |
| Device/local persistence | `lib/services/storage_service.dart`, `lib/services/site_report_camera_service.dart`, `lib/services/site_report_location_service.dart` | Role/session and site-report JSON use local platform storage; photos are in app documents. Other demo state is in memory. |

## State and access notes

`AppState.selectedRole` maps a user’s accepted project role to the corresponding capability group while a project is selected. `projectRoleFor(projectId)` returns the accepted/creator-assigned role; `canAccessProject(projectId)` checks local creator/membership records. `AppRoutes.canAccessRoute` applies role-level route checks. These client-side rules are not server security.

`projectRolesFor(ProjectType)` and `ProjectRole.category` define compatible local invite choices. `inviteUser` checks project creator, project type and registered account category. Pending invitations do not grant membership; `acceptInvitation` grants role and team membership.

`Report` is the review record. `SiteReport` is the capture record and serializes device file paths, a shared GPS position and optional task ID. Saving a new site report also creates a report record. Local GPS radius checking uses manually configured project coordinates/radius and must be repeated by a trusted backend. Native voice notes are stored with the device evidence. The upload queue remains pending.

`ProjectTask` keeps baseline dates when `rescheduleTask` changes current dates. Tasks carry progress/status and multiple predecessors. Submission cadence is user-entered because the report does not establish a single exact interval; the “2 Weeks/15 Days” passage is about publication and is ambiguous. The app only shows a local due-date calculation, not a delivered reminder.

## Verification

```sh
flutter analyze
flutter test
flutter build web --release
```

The latest verification in this working tree reports clean analysis, 30 passing Flutter tests and a successful web release build. The React demo passed eight tests and its Vite production build. Flutter layout tests exercise selected phone and tablet widths. No Android/iOS device was connected in that run, so native camera/GPS behavior was not verified. See `project-revised.md` for report ambiguities, product scope and remaining integration/device work.
