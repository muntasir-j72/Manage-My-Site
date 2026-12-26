# ManageMySite: codebase navigation and design notes

Snapshot: 15 December 2026, based on the working tree of `old_manage_my_site`, including uncommitted changes. Paths below are relative to that project root. The design reference is `/Users/muntasirjamadar/Downloads/Report.pdf` (103 PDF pages); `PHASE_II_AUDIT.md` is a detailed module gap register. The PDF is project reference material, not an instruction file. Recheck the code and report before implementing a requirement.

## Project at a glance

This is a Flutter construction-project management **prototype** with builder, engineer, contractor, project manager and viewer experiences. It has demo dashboards, projects, planning, team, queries and report review, plus device-local site photo/GPS capture. `lib/data/mock_data.dart` supplies users, projects and initial reports. There is no Spring Boot API, PostgreSQL database, real authentication, remote evidence storage or React web application in this repository. The report describes those as part of the intended full system. Client checks and selectable demo roles do not provide production security.

Start with:

1. `pubspec.yaml`: package dependencies, Dart SDK `^3.13.5` and registered logo asset.
2. `lib/main.dart` → `lib/app/app.dart`: startup, minimum two-second splash, state initialization, Provider and home selection.
3. `lib/app/routes.dart` + `lib/data/navigation_data.dart` + `lib/screens/shell/app_shell.dart`: route guards, screen construction, navigation by role and shell.
4. `lib/state/app_state.dart`: shared `ChangeNotifier`, sessions, selected project, team, query, report and site-report actions.
5. `lib/data/mock_data.dart`, `lib/models/` and `lib/services/`: demo data, records, local storage and device services.
6. `test/` and `PHASE_II_AUDIT.md`: current behavior checks and comparison with the design.

## Where to make changes

| Area | Primary files | Current behavior |
| --- | --- | --- |
| Startup and appearance | `lib/main.dart`, `lib/app/app.dart`, `lib/app/theme.dart`, `lib/widgets/manage_my_site_logo.dart` | Owns and initializes `AppState`; exposes it through Provider; common theme and logo. |
| Sign-in and validation | `lib/screens/role_selection_screen.dart`, `lib/screens/login_screen.dart`, `lib/security/validators.dart` | Local role selection and form validation; no credential verification or actual account service. |
| Navigation and access | `lib/app/routes.dart`, `lib/data/navigation_data.dart`, `lib/screens/shell/app_shell.dart`, `lib/security/access_control.dart` | Named routes, role-specific menu and local route/project helpers; check both access-control implementations when changing permissions. |
| Dashboard | `lib/screens/dashboard/dashboard_screen.dart`, `lib/widgets/dashboard/metric_card.dart` | Role-specific overview, metrics and quick actions backed by mock/in-memory data. |
| Projects and workspace | `lib/screens/projects/projects_screen.dart`, `lib/screens/projects/project_workspace_screen.dart`, `lib/widgets/project_card.dart`, `lib/models/project.dart` | Lists and selects demo projects; new project action is not connected to a backend. |
| Planning | `lib/screens/planning/planning_screen.dart` | Synthetic milestones and report-based views; not a persistent task/schedule editor. |
| Team | `lib/screens/team/team_screen.dart`, `lib/models/team_member.dart`, `lib/state/app_state.dart` | Project member view; builder add/edit/remove is in memory, project manager has read-only view. |
| Report workflow | `lib/screens/reports/reports_screen.dart`, `lib/screens/reports/report_detail_screen.dart`, `lib/screens/reports/contractor_reports_screen.dart`, `lib/models/report.dart`, `lib/state/app_state.dart` | Demo private review and publishing workflow for in-memory `Report` records. |
| Field evidence | `lib/screens/reports/geo_tagged_report_screen.dart`, `lib/models/site_report.dart`, `lib/services/site_report_camera_service.dart`, `lib/services/site_report_location_service.dart` | Before/after camera photos, description and GPS saved on the device as a separate `SiteReport`. |
| Queries | `lib/screens/queries/queries_screen.dart`, `ProjectQuery` in `lib/state/app_state.dart` | Search/submit and builder response in memory. |
| Resources | `lib/screens/resources/resources_screen.dart` | Local hard-coded resources and category filters. |
| Notifications, audit, settings | `lib/app/routes.dart` | Placeholder screens, not complete modules. |
| Storage | `lib/services/storage_service.dart`, `lib/models/site_report.dart` | Secure storage for role/expiry; preferences for remember flag and JSON site reports. |
| Shared UI | `lib/widgets/mms_ui_components.dart`, `lib/widgets/project_card.dart`, `lib/widgets/dashboard/metric_card.dart` | Shared cards/badges; many feature-specific widgets remain in screen files. |

`lib/screens/home_screen.dart` is only a TODO. `lib/app/home_screen.dart` is a separate simple role display and is not the main home path. The platform directories contain native runners; `build/`, `.dart_tool/`, IDE files, generated Flutter configuration and plugin registrants are not the starting point for feature work.

## Startup, roles and persistence

`ManageMySiteApp` creates `AppState`, calls `init()`, waits at least two seconds, then displays role selection or a dashboard shell. Screens commonly use `context.watch<AppState>()` for reads and `context.read<AppState>()` for actions. Changes notify listeners.

`UserRole` is in `lib/models/user.dart`: `builder`, `engineer`, `contractor`, `projectManager`, `viewer`. The login callbacks pass the selected role to `AppState.login`; the entered password is not checked against an identity provider. `currentUserId` is the first mock user matching the role. This is demo behavior, including for sign-up.

`StorageService.saveSession` stores role and an eight-hour expiry in secure storage and stores the remember flag in shared preferences. `AppState.init` restores a valid role without checking that stored flag and sets `rememberMe` true; even a login with `rememberMe: false` writes a session. Selected project, ordinary reports, queries and team edits are in memory. Site reports are JSON in shared preferences, and the camera service copies captured images into app documents; this is local storage, not upload, offline synchronization or protected shared evidence. Malformed saved site-report JSON can interrupt initialization.

`AppRoutes.canAccessRoute` guards named navigation and recognizes `/reports/<id>`. `AppAccessControl` separately defines route and assigned-project checks; they differ (e.g. the route generator handles `/resources` and report-detail routes). Project filtering frequently compares roles rather than actual identities; planning can fall back to all mock projects, and selecting/submitting a site report does not establish project membership. Viewer detail restricts unpublished reports, but other roles are not project-scoped. Review state mutations and feature filtering as well as routes; there is no server-side authorization.

## Report and evidence flow

There are **two independent models**:

- `Report` (`lib/models/report.dart`) is the mock/in-memory review object. In `AppState`, engineer approval moves `engineerReview` → `builderReview`, builder approval → `readyToPublish`, and builder publication → `published`. Engineer decline with a reason moves to `contractorRevision`; the report author can resubmit to `engineerReview`. Builder decline with a reason moves to `engineerRevision`; an engineer revision note returns it to `builderReview`. Builder withdrawal requires a reason; builder can republish a withdrawn report. State methods check relevant role and stage, but do not establish real project membership or server authorization. Changes do not persist across restart. The contractor list also filters ordinary reports by a hard-coded demo submitter name.
- `SiteReport` (`lib/models/site_report.dart`) is a separate device-local record. The contractor capture screen requires a before image, after image, description, chronological capture times and GPS; `addSiteReport` checks role, mock project, fields and coordinate bounds before storing. Earlier saved records may lack after-image fields. The list screen displays local records; they do **not** become reviewable `Report` objects or reach an engineer/backend. The GPS record is a single position, refreshed during capture; it is not separate location metadata for each photo. Project-radius validation, task assignment and sync are absent.

`lib/services/site_report_camera_service.dart` uses `image_picker` and `path_provider`; `lib/services/site_report_location_service.dart` uses `geolocator`. Native camera/location declarations are in `android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist`. Review actual device permissions, platform support, file lifecycle and error handling for capture changes. Android currently uses an example application ID and debug signing for release (`android/app/build.gradle.kts`); configure proper identity and release signing before distribution.

## Reference report: intended system versus prototype

Report sections 5, 6.1, 6.3, 6.5, 6.6 and 7.2 describe a Flutter field client and React web client sharing a Spring Boot REST API, JWT/project-scoped RBAC, PostgreSQL and protected object storage. The intended backend enforces permissions, GPS project-radius validation, review sequence and publication. Its modules include organization/project membership, WBS/tasks/milestones and scheduling, evidence and verification, private and government approvals, progress, dashboards, queries, cost, notifications, audit/version history, AI-assisted checklists and offline synchronization.

The intended private flow is contractor evidence → engineer verification/report → builder approval and publication. Government flow is contractor → team engineer → government contractor → junior engineer → deputy engineer → executive engineer → publication. Rejections need reasons; the report also says to return one step, although some passages describe private builder rejection differently. Resolve such inconsistencies with the project owner before designing workflow rules. The report describes task-based progress and publication-driven timeline/Gantt updates, viewer access to published data, and project managers monitoring/reminding without approval authority. AI checklists are advisory; they must not make approval decisions.

Most of these are planned, not implemented. For module-by-module status and missing pieces, see `PHASE_II_AUDIT.md`. Hosting, object storage, messaging, AI provider and some cost-entry authority are unspecified or marked for later decisions in the report. Avoid presenting mock metrics or local checks as a completed backend.

## Tests and local development

From the project root, with a compatible Flutter/Dart SDK:

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

| Test file | Focus |
| --- | --- |
| `test/widget_test.dart` | App startup smoke test. |
| `test/login_screen_test.dart` | Login/role forms, routes, responsive layouts and selected-role forwarding. |
| `test/contractor_dashboard_site_report_test.dart` | Contractor dashboard layout, action and selected-project navigation. |
| `test/contractor_site_report_layout_test.dart` | Site report form layout on phone/tablet widths. |
| `test/site_report_test.dart`, `test/report_photo_test.dart` | Site report serialization and report-photo coordinate copying. |
| `test/site_report_submission_test.dart` | Local evidence validation, persistence and rollback using a fake store. |
| `test/report_workflow_test.dart` | Private review stages, roles, reasons, resubmission and withdrawal. |
| `test/viewer_project_overview_test.dart` | Viewer project overview rendering/navigation. |

The prior verification recorded in this chat on 14 December 2026 was 21 passing Flutter tests and clean analysis; rerun them for the current tree. These tests do not establish backend security, cross-user access, actual camera/GPS permissions, device file behavior, synchronization or deployment readiness. A previous macOS debug launch built but hit a Keychain entitlement error; check signing/entitlements on the target machine. Chrome was used for a prototype debug run, not proof of mobile hardware behavior.
