# Phase II implementation audit

This is the **current** frontend audit of the Flutter prototype compared with `Report.pdf` and the clarified scope. Demo behavior is not a claim of production readiness.

| Report module | Current local frontend | Remaining work |
| --- | --- | --- |
| Authentication and project RBAC | Common registration categories, demo login, compatible project-role invitation/acceptance, local project membership checks. | Credential verification, identity, durable membership, JWT and server-side authorization. |
| Organization and projects | Private/government project creation; Builder creates private and Engineer/Executive Engineer creates government projects; configurable submission interval and optional site coordinates/radius. | Organizations, project editing, durable persistence and shared invitations. |
| Planning and scheduling | WBS task records, role assignment, editable milestones, multiple predecessors with cycle checks, baseline/current dates, manual progress/status, Gantt-style comparison and local next-due display and progress calculated from published evidence. | Automatic schedule recalculation, shared schedule approval and notification delivery. |
| Field evidence | Before/after photos, description, timestamps, GPS, optional task link and native voice notes, client-side radius check, local save and local review-report creation. | GPS validation on server, upload, reliable offline queue/sync and native device verification. |
| Evidence verification | Reviewable local evidence reports and advisory verification prompts. | AI-generated checklist/provider, official durable report versions and secure evidence linkage. |
| Approval workflow | Private engineer/builder transitions and government TE → GC → JE → DE → EE sequence, with reasoned rejection and local publication. | Durable workflow/history, reviewer assignment, authoritative server enforcement and shared notifications. |
| Project manager | Monitoring views and local reminder event recording without approval controls. | Real delivery, pending duration/notifications and server-backed cross-user visibility. |
| Viewer and queries | Viewer published-report restriction in detail; project-role query routing, response and forwarding history. | Durable query history, strict shared-data visibility and backend permission enforcement. |
| Resource usage and estimates | Manual project resource estimates/actual usage, unit costs and variance. | Durable task-level consumption and full accounting remains out of scope. |
| Notifications and audit | Local activity entries for project, invite, report, task, query and resource changes. | Push/in-app delivery state, append-only server audit and immutable published versions. |
| Offline synchronization | Captured report JSON and photo files are saved locally. | Queued retries, deduplication, conflict handling, sync status and persistence for other new demo records. |
| Platforms and operations | Flutter frontend and a separate React demo with account, invitation and project-specific web access rules. | Spring Boot/PostgreSQL API, object storage, deployment and production integrations. |

The report leaves product/provider decisions open, including hosting, messaging, object storage, AI and some cost-entry authority. The “2 Weeks/15 Days” passage describes post-approval publication and is ambiguous; it is not used as the submission interval. The UI lets a project creator enter the agreed cadence instead. Client-side checks do not secure shared data.
