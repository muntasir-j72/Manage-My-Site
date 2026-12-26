# ManageMySite project

This document describes the intended project and the Flutter mobile and React web demos in `old_manage_my_site`. It reflects the Phase I `Report.pdf`, the project owner's scope clarifications, and the current working tree, including uncommitted changes. Intended features are distinguished from implemented behavior. See `codex.md` for code navigation and `PHASE_II_AUDIT.md` for the current module gap inventory.

## Purpose and scope

ManageMySite enables stakeholders and government authorities to view and monitor construction-project progress. It connects planned activities, site evidence, engineering verification, approvals and published progress for private and government projects, each with its own workspace and participants. The intended audience includes builders, contractors, subcontractors, engineers, project managers, government authorities and viewers. GPS or photographs alone cannot prove construction quality or work completion.

The current scope is gathering evidence, updating progress, and maintaining resource usage and estimates when manually updated by authorized people. Planning, review, queries and monitoring support that scope. It excludes billing, payroll, accounting and a contractor marketplace. Estimated/actual project cost and variance are distinct from full accounting. Task-based progress is not a direct measure of quality, expenditure or exact physical completion. See report sections 2.2–2.4 and 5.

The mobile application is intended for all applicable project roles. The web application is intended for all applicable roles except the contractor in a private project and the subcontractor in a government project; those field roles use mobile. This is the intended product scope, not a claim that all of these roles or platforms exist today.

## Design: end-to-end process

1. An authorized project authority establishes a private or government project, project memberships and a plan with milestones, WBS, tasks, assignments, dates and dependencies. Timeline and Gantt views derive from that plan. Baseline dates remain unchanged when approved changes update current dates.
2. The responsible field participant submits progress according to the applicable project schedule, capturing one before photo, one after photo, work description, timestamps and GPS, with an optional voice note described in the report. The design calls for camera capture, task association and validation against the project's configured location/radius. Authorized people manually update resource usage and estimates. Location validation is not proof of work quality.
3. The assigned engineer or team engineer reviews evidence against the plan and prepares the official report. Private-project review then proceeds to the builder; government review proceeds to government contractor, junior engineer (JE), deputy engineer (DE), then executive engineer (EE). Government approvals are sequential, even where several authorities are notified at once.
4. Rejections require a recorded reason and return for correction. After the required approvals and publication, authorized viewers can see published data; task completion informs progress, timeline and Gantt views. The report generally describes progress updates **after publication**, not merely after an evidence submission. Its progress algorithm treats a project without planned tasks as unavailable rather than 0%.
5. Project managers monitor permitted information and can issue reminders without gaining approval authority. Viewers have read-only access to permitted published records. Each authority can raise work-related clarification queries to the next lower authority, which can pass them further down when needed; the response and resolution must remain traceable through the chain. Audit/version records and notifications are intended to trace and communicate significant events.

The report mentions government automatic publication after “2 Weeks/15 Days” in its overview, whereas later sections describe publication by an authorized final authority; two weeks and 15 days are not identical. This passage concerns publication after approval, so it should not be used to infer the scheduled **submission** interval. Follow the report's submission schedule and confirm the exact cadence where not specified. Planning ownership and the private rejection destination also vary across passages. Confirm these details before implementing policy. See sections 2.4, 6.3, 6.5 and 6.6.

## Intended system architecture

The design calls for a Flutter mobile application and a React web interface, with the role availability described above, sharing a Spring Boot REST backend. JWT identifies users; the backend enforces project-specific roles and validates business operations. PostgreSQL stores structured records; protected document/object storage holds photos and attachments, with references in the database. The report proposes a modular monolith, with logical modules for identity, projects, planning, evidence, approvals, publication/progress, dashboards, queries, resource usage, estimates, notifications, history and offline sync. External storage, hosting and messaging providers are not fully specified.

The report assigns business rules such as authorization, GPS-radius checks, sequential approval, publication and progress calculation to the backend. It describes preserving captured data offline and retrying synchronization without duplicate submissions or data loss. User interfaces and local demo checks alone cannot guarantee those shared-system properties. See sections 6.1, 6.5–6.6 and 7.3.

## Mobile application: current state

This repository now contains a broader Flutter frontend prototype with local demo flows for private and government projects. It uses `provider`/`ChangeNotifier`, role-based navigation, mock seed records and in-memory project state. Common account categories, project-specific compatible role invitations, invitation acceptance and effective project roles are implemented locally. Login and sign-up still do not authenticate against a server; created demo accounts, projects, invitations, plans, resources, queries, events and approvals are not durable across restarts. The separate React demo lives in `react-web/` and uses its own session data. The backend, database and cross-client synchronization remain to be integrated.

| Area | What exists today | Remaining gap against the report |
| --- | --- | --- |
| Access and identity | Demo sign-in; common account categories; compatible project-role invites; acceptance; project-scoped effective roles and client checks. | Credentials, account/invitation persistence and trusted authorization require the backend. Client checks are not security boundaries. |
| Projects and team | Private/government project type selection; Builder private creation and Engineer/Executive Engineer government creation; team invitations; membership-based project selection. | No organization setup, server persistence, or cross-device invite delivery. |
| Planning and progress | WBS task records, role assignments, multiple predecessors with cycle checks, editable milestones, baseline/current dates, Gantt-style timeline, manual task status/progress, completion flags applied on report publication, submission interval and local due-date display. | Automatic schedule recalculation and server-enforced progress remain open. |
| Field evidence | Before/after camera capture, description, timestamps, GPS, optional task association and native voice-note recording/playback, client-side configured radius check and local save. Submission creates a reviewable local report. | Server GPS validation, offline synchronization and native-device evidence verification remain open. |
| Review and publication | Private engineer/builder flow; government sequential Team Engineer → Government Contractor → JE → DE → EE approvals; reasoned rejection; local publication; local advisory evidence prompts and activity events. | AI-generated checklist/provider, shared durable workflow, official immutable versions and backend-enforced authority checks remain outstanding. |
| Queries | Project-role routing down private/government authority chains, response, forwarding and local forwarding history. | Durable message history, delivery/notification and server authorization remain outstanding. |
| Resources and estimates | Authorized local entry/edit of estimated and used quantities, unit costs, total estimate/actual cost and variance. | No server persistence, detailed task-level consumption ledger or full accounting (which is outside scope). |
| Manager/viewer | Project-scoped monitoring views; project manager can record a local reminder event; viewer report detail is restricted to published reports. | Published-only rules need consistent server enforcement; reminder delivery and a real notification provider do not exist. |
| Offline | Camera files and site-report JSON can be saved on device; other new demo records remain local memory state. | No queued retries, deduplication, conflict resolution or complete offline behavior. |

The two report models are important: `SiteReport` is the locally saved field-capture object and `Report` is the review workflow object. New site submissions create a linked reviewable report and can include a task association. When project coordinates and radius are configured, the app checks the captured GPS against that radius on the client. The check does not replace backend validation. A single captured position is stored, voice notes play locally on the recording device and there is no upload queue, and existing saved records can lack newer after-photo fields.

In the private demo workflow, engineer approval moves a report to builder review; engineer decline returns it to contractor revision. Builder approval makes it ready for publication, and builder decline returns it for engineer revision. Builder can publish, withdraw with a reason, and republish. Government reports advance sequentially through Team Engineer, Government Contractor, Junior Engineer, Deputy Engineer and Executive Engineer, then become ready for publication. Queries can be forwarded down the same role chain. These are local state transitions rather than a durable multi-user workflow. Client-side project filtering is not security.

## State, files and navigation

`lib/main.dart` starts `lib/app/app.dart`, which initializes a single `AppState`, shows a launch screen and supplies state with Provider. `lib/app/routes.dart`, `lib/data/navigation_data.dart` and `lib/screens/shell/app_shell.dart` define route handling and role navigation. `lib/state/app_state.dart` owns session, selected project, memberships, invitations, project tasks, resource records, queries, reports, site reports and local activity events. `lib/models/` contains project, task, resource, report and event records; `lib/screens/` contains feature UI; `lib/services/` contains storage, camera and location services. `lib/security/` has local route/project checks and field validators.

`StorageService` uses secure storage for a selected role and an eight-hour expiry, and shared preferences for site-report JSON and a remember flag. At initialization a valid role is restored without consulting the saved remember flag. Photos are copied to the device's application documents directory. Mock report, team, query and project-selection changes are in memory and reset after restart. Local storage is not a substitute for access-controlled server storage.

See `lib/screens/activity_screen.dart` for local update/history events and settings. `lib/screens/reports/geo_tagged_report_screen.dart` and camera/location services implement field capture; `lib/screens/reports/report_detail_screen.dart` shows local review controls and advisory evidence prompts. Project access is checked against local identities and memberships where implemented, but these client checks are not reliable security for a shared system.

## Run and test

From the repository root with a Flutter SDK compatible with `pubspec.yaml` (Dart `^3.13.5`; the current lockfile requires Flutter `>=3.44.0`):

```sh
flutter pub get
flutter devices
flutter run -d chrome
flutter analyze
flutter test
```

For mobile, choose an Android device ID from `flutter devices` and run `flutter run -d <device-id>`. Camera and GPS need real-device testing and appropriate permission grants; Android permissions are declared in `android/app/src/main/AndroidManifest.xml` and iOS descriptions in `ios/Runner/Info.plist`. Android currently has an example application ID and debug signing for release builds; production signing/identity remain to be configured.

Demo login accepts a syntactically valid email and password, for example `demo@example.com` and `DemoPass1!`; these do not represent a real account. The previous macOS debug launch encountered a Keychain entitlement error. Chrome is useful for exploring the interface but does not establish Android hardware behavior.

The current Flutter tests cover login and category UI, responsive layouts, contractor capture navigation, serialization, report transitions, viewer overview, project type/role compatibility, accepted invitations, task/resource state, evidence-to-task linkage, radius rejection and sequential government approval. The latest verification ran clean `flutter analyze`, 30 passing Flutter tests and a successful `flutter build web --release`. The React demo passed eight tests and its production build. No Android device was connected for microphone, camera or GPS hardware verification. These checks do not establish secure authorization, complete offline sync, backend integration or production notification delivery.

## Next work

Remaining work is primarily integration and device validation: connect local interfaces to the Spring Boot API; persist identity, project memberships, tasks, resources, queries and approvals; enforce project-role authorization server-side; store photos securely; implement reliable offline synchronization and notification delivery; and verify camera, GPS and permission flows on Android/iOS devices. Keep local demo activity clearly distinct from durable audit records. The React client enforces demo memberships, including mobile-only access for private contractors and government subcontractors.
