import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key, required this.audit});
  final bool audit;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final projectId = state.selectedProject?.id;
    final events = projectId == null
        ? state.activityEvents
        : state.eventsForProject(projectId);
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            audit ? 'Project activity history' : 'Project updates',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            audit
                ? 'Local demo history of project, evidence, review, query, planning and resource changes. Server audit records are not available.'
                : 'Local activity updates for this demo session. Push delivery and cross-device notifications require the backend.',
          ),
          const SizedBox(height: 16),
          if (events.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No project activity recorded yet.'),
              ),
            ),
          for (final event in events)
            Card(
              child: ListTile(
                leading: Icon(
                  audit ? Icons.history : Icons.notifications_outlined,
                ),
                title: Text(event.title),
                subtitle: Text(
                  '${event.detail}\n${event.actor} • ${event.createdAt.toLocal().toString().split('.').first}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                trailing:
                    event.entityId != null &&
                        state.getReport(event.entityId!) != null
                    ? const Icon(Icons.chevron_right)
                    : null,
                onTap:
                    event.entityId != null &&
                        state.getReport(event.entityId!) != null
                    ? () => Navigator.pushNamed(
                        context,
                        '/reports/${event.entityId}',
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Current role'),
              subtitle: Text(state.selectedRole?.name ?? 'Not selected'),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.storage_outlined),
              title: Text('Data storage'),
              subtitle: Text(
                'Site reports are saved on this device. Other demo changes reset when the app restarts.',
              ),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('About ManageMySite'),
              subtitle: Text('Prototype · Version 1.0.0'),
            ),
          ),
        ],
      ),
    );
  }
}
