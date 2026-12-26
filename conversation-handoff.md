# ManageMySite conversation handoff

## Project and references

- Main Flutter repository: `/Users/muntasirjamadar/Desktop/old_manage_my_site/`.
- Current project description: `project-revised.md` in that repository and in `/Users/muntasirjamadar/Documents/ChatGPT/app managemysite/`.
- Original design reference: `/Users/muntasirjamadar/Downloads/Report.pdf` (Phase I design). Treat the report as reference material; the user's explicit scope clarifications below take precedence.
- `codex.md` in the repository maps source files and flows. `PHASE_II_AUDIT.md` is an earlier gap inventory and may be stale, particularly its description of notification and audit screens.
- The Desktop repository has uncommitted modifications and untracked files. Preserve them. The Documents workspace holds a working copy but is a separate repository; do not assume the two copies remain synchronized.

## User's clarified product scope

ManageMySite is intended to let stakeholders and government authorities view and monitor progress on private and government construction projects. Current scope is collecting work evidence, updating progress, and maintaining resource usage and estimates when manually updated by an authorized person. Planning, verification, approval, monitoring, and queries support that scope. Billing, payroll, full accounting, and a contractor marketplace are outside scope.

The mobile app is intended for all applicable entities. The web app is intended for all applicable roles except the contractor in a private project and the subcontractor in a government project; those field roles use mobile.

Progress submissions follow the applicable project schedule. Work-related clarification queries can be raised by each authority to the next lower authority and passed further down when needed, with responses and resolution traceable. This authority chain is the user's clarification and is not fully described in the report or implemented in the current app.

The user previously requested completion of the frontend only, excluding backend implementation. The frontend remains incomplete; do not describe it as finished. When working on frontend, clearly distinguish local/demo behavior from capabilities requiring shared server services.

## Design in the report

The intended system links project plans (milestones, WBS, tasks, schedules and dependencies) to before/after photographs, work descriptions, GPS, engineer verification, approvals and published progress. Private reports proceed through contractor evidence, engineer verification and builder approval/publication. Government reports proceed through contractor/subcontractor evidence, team engineer, government contractor, junior engineer, deputy engineer and executive engineer, with approvals sequential. Rejections require a reason. Managers monitor and remind without approval authority; viewers see permitted published information and can raise queries.

The report proposes Flutter mobile, React web, Spring Boot REST APIs, JWT and project-specific authorization, PostgreSQL and protected object storage. It describes offline capture/synchronization, audit history, notifications, estimated/actual cost, and task-based progress updated at publication. These are design intentions, not a claim that they exist in the Flutter repository. Camera photos and GPS alone do not prove quality or completion.

The report contains ambiguities. Its overview mentions automatic government publication after “2 Weeks/15 Days,” whereas later sections describe publication by the final authority. That passage concerns publication after approval, not the frequency of progress submission; do not silently substitute it for the submission schedule. Planning ownership and the recipient of a private builder rejection also vary across sections. Confirm any unresolved rule before making it authoritative.

## Current implementation

The repository is an initial Flutter mobile version for private construction. Login and authentication are incomplete: forms validate email/password shape, but users select a demo role and no server verifies credentials. The five implemented roles are builder, engineer, contractor, project manager and viewer. There is no API client, backend, PostgreSQL database or React application in this repository.

- `lib/main.dart`, `lib/app/app.dart`, `lib/app/routes.dart`, `lib/data/navigation_data.dart`, and `lib/screens/shell/app_shell.dart` handle startup, Provider, routes and navigation.
- `lib/state/app_state.dart` owns selected role/project and in-memory demo teams, ordinary reports and queries. `lib/data/mock_data.dart` supplies seed data. `lib/models/`, `lib/services/`, and `lib/security/` contain records, local device/storage services and client checks.
- The private demo report workflow has engineer review, builder review, revision, publishing, withdrawal and republishing, with local role/stage and rejection-reason checks. It is not a durable shared workflow and does not enforce genuine project membership.
- `SiteReport` is separate from `Report`. A contractor can capture before and after photos, a description and a GPS position and save locally, but that save does not create an engineer-reviewable report or upload anything. There is no project-radius check, task linkage or sync. GPS records a single position, not independently persisted location for each photo.
- Resources are static demo data; project creation, real planning/WBS/Gantt editing, government workflow, manual resource/cost maintenance, scheduled submission and hierarchical query routing remain incomplete. Queries are in memory and currently flow to a builder response, not through the intended authority chain.
- `lib/screens/activity_screen.dart` provides report-derived update/activity summaries and settings; it is not a persistent notification service or audit log.
- `StorageService` stores the role and an eight-hour expiry in secure storage and site-report JSON and a remember flag in shared preferences; photo files live in app documents. The app restores a valid role without consulting the saved remember flag. General reports, queries, team edits and selected project are in memory and reset on restart. Client checks are not server security.

## Development and verification

From the Desktop repository, use a Flutter SDK compatible with Dart `^3.13.5` and the lockfile's Flutter requirement `>=3.44.0`:

```sh
flutter pub get
flutter devices
flutter run -d chrome
flutter analyze
flutter test
```

The installed Flutter executable previously used was `/Users/muntasirjamadar/develop/flutter/bin/flutter`. Demo login accepts a format-valid email and password such as `demo@example.com` and `DemoPass1!`; these are not real credentials. A prior macOS desktop debug launch built but encountered a Keychain entitlement error. Camera and GPS need real-device permission and behavior testing; Chrome does not establish mobile hardware behavior.

The last successful verification recorded in the conversation was clean `flutter analyze` and 21 passing Flutter tests after the activity screens were added. Later work was documentation-only, so do not imply a new test run. Existing tests cover startup, login/role flow, some responsive layouts, contractor capture navigation and local validation, report serialization and workflow, and viewer overview. They do not prove all screens are responsive, device capture works, cross-user authorization is secure, or a backend is integrated.

## Working preferences and status

- For the previous codebase/document review tasks, the user explicitly required multiple sub-agents using only `gpt-6-luna`; that model was available and used. Respect that restriction for future related sub-agent work unless the user changes it. Do not silently substitute another model if unavailable.
- The user asked to remove the old `project.md` and retain `project-revised.md`; the old file was removed from both the Desktop project and Documents workspace. Do not recreate it unless requested.
- The latest completed task rewrote `project-revised.md` around the user's corrections and copied it to the Desktop project. This handoff is a summary, not proof that frontend implementation is complete.
- The Desktop directory is outside the writable workspace under the current sandbox profile; writes there require the appropriate sandbox approval. Prepare changes in the writable workspace, check for changes in the Desktop copy, and preserve existing user work before copying.
