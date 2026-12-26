import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../models/project.dart';
import '../../models/site_report.dart';
import '../../models/user.dart';
import '../../services/site_report_camera_service.dart';
import '../../services/site_report_location_service.dart';
import '../../services/site_report_voice_service.dart';
import '../../state/app_state.dart';

class GeoTaggedSiteReportScreen extends StatefulWidget {
  const GeoTaggedSiteReportScreen({super.key});

  @override
  State<GeoTaggedSiteReportScreen> createState() =>
      _GeoTaggedSiteReportScreenState();
}

class _GeoTaggedSiteReportScreenState extends State<GeoTaggedSiteReportScreen> {
  final _descriptionController = TextEditingController();
  final _cameraService = SiteReportCameraService();
  final _locationService = SiteReportLocationService();
  final _voiceService = SiteReportVoiceService();
  String? _voiceNotePath;
  bool _isRecording = false;
  bool _voiceBusy = false;

  String? _photoPath;
  String? _afterPhotoPath;
  String? _taskId;
  bool _markTaskComplete = false;
  DateTime? _afterCapturedAt;
  Position? _position;
  DateTime? _capturedAt;
  String? _locationError;
  bool _isCapturing = false;
  bool _isLocating = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    _voiceService.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceNote() async {
    if (_voiceBusy) return;
    setState(() => _voiceBusy = true);
    try {
      await _voiceService.stopPlayback();
      if (_isRecording) {
        final path = await _voiceService.stopRecording();
        if (mounted) {
          setState(() {
            _isRecording = false;
            _voiceNotePath = path;
          });
        }
      } else {
        final started = await _voiceService.startRecording();
        if (!mounted) return;
        if (!started) {
          _showMessage(
            'Microphone permission is required to record a voice note.',
          );
          return;
        }
        setState(() {
          _isRecording = true;
          _voiceNotePath = null;
        });
      }
    } on Exception {
      if (mounted) _showMessage('Unable to record a voice note.');
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  Future<void> _capturePhoto({bool after = false}) async {
    if (_isCapturing || _isSubmitting) return;
    setState(() {
      _isCapturing = true;
      _locationError = null;
    });

    try {
      final photo = await _cameraService.capturePhoto();
      if (!mounted) return;
      if (photo == null) return;

      setState(() {
        if (after) {
          _afterPhotoPath = photo.path;
          _afterCapturedAt = DateTime.now();
        } else {
          _photoPath = photo.path;
          _capturedAt = DateTime.now();
        }
      });
      await _captureLocation();
    } on SiteReportCameraException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('The camera could not be opened. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  Future<void> _captureLocation() async {
    if (_isLocating || _isSubmitting) return;
    setState(() {
      _isLocating = true;
      _locationError = null;
    });

    try {
      final position = await _locationService.captureCurrentPosition();
      if (!mounted) return;
      setState(() {
        _position = position;
      });
    } on SiteReportLocationException catch (error) {
      if (!mounted) return;
      setState(() {
        _position = null;
        _locationError = error.message;
      });
      _showMessage(error.message);
    } on Exception {
      if (!mounted) return;
      const message =
          'Unable to get the current GPS location. Check GPS availability '
          'and try again.';
      setState(() {
        _position = null;
        _locationError = message;
      });
      _showMessage(message);
    } finally {
      if (mounted) {
        setState(() {
          _isLocating = false;
        });
      }
    }
  }

  Future<void> _viewLocation() async {
    final position = _position;
    if (position == null) return;

    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${position.latitude},${position.longitude}',
    });

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _showMessage('No map app is available to open this location.');
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message);
    } on Exception {
      if (mounted) {
        _showMessage('Unable to open the map for this location.');
      }
    }
  }

  Future<void> _submitReport(Project project) async {
    if (_isSubmitting) return;
    final photoPath = _photoPath;
    final position = _position;

    if (photoPath == null || photoPath.isEmpty) {
      _showMessage('Capture a before-work photo before submitting.');
      return;
    }
    if (_afterPhotoPath == null || _afterPhotoPath!.isEmpty) {
      _showMessage('Capture an after-work photo before submitting.');
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      _showMessage('Describe the work before submitting.');
      return;
    }
    if (_capturedAt == null ||
        _afterCapturedAt == null ||
        _afterCapturedAt!.isBefore(_capturedAt!)) {
      _showMessage('The before photo must be captured before the after photo.');
      return;
    }
    if (position == null) {
      _showMessage('A GPS location is required for a geo-tagged site report.');
      return;
    }

    final appState = context.read<AppState>();
    final contractorId = appState.currentUserId;
    if (contractorId == null || appState.selectedRole != UserRole.contractor) {
      _showMessage('A contractor session is required to submit this report.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await appState.addSiteReport(
        SiteReport(
          id: 'site-${DateTime.now().microsecondsSinceEpoch}',
          projectId: project.id,
          contractorId: contractorId,
          photoPath: photoPath,
          afterPhotoPath: _afterPhotoPath,
          afterCapturedAt: _afterCapturedAt,
          latitude: position.latitude,
          longitude: position.longitude,
          capturedAt: _capturedAt ?? DateTime.now(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          taskId: _taskId,
          taskComplete: _markTaskComplete,
          voiceNotePath: _voiceNotePath,
        ),
      );
      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      Navigator.pushReplacementNamed(context, '/contractor-reports');
      messenger.showSnackBar(
        const SnackBar(content: Text('Site report saved on this device.')),
      );
    } on Exception {
      if (mounted) {
        _showMessage(
          'The report could not be saved locally. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final project = appState.selectedProject;

    if (appState.selectedRole != UserRole.contractor || project == null) {
      return Scaffold(
        backgroundColor: MMSColors.background,
        appBar: AppBar(title: const Text('Site Report')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Select a project from the contractor workspace to create a '
              'site report.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: MMSColors.background,
      appBar: AppBar(
        title: const Text('Site Report'),
        backgroundColor: MMSColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _sectionCard(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.business_outlined,
                        color: MMSColors.navy,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PROJECT',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: MMSColors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: .8,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              project.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (!kIsWeb)
                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeading(context, 'VOICE NOTE'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isSubmitting || _voiceBusy
                                    ? null
                                    : _toggleVoiceNote,
                                icon: Icon(
                                  _isRecording ? Icons.stop : Icons.mic_none,
                                ),
                                label: Text(
                                  _isRecording
                                      ? 'Stop Recording'
                                      : 'Record Voice Note',
                                ),
                              ),
                            ),
                            if (_voiceNotePath != null)
                              IconButton(
                                tooltip: 'Play voice note',
                                onPressed: () async {
                                  try {
                                    await _voiceService.play(_voiceNotePath!);
                                  } catch (_) {
                                    _showMessage(
                                      'Unable to play this voice note.',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.play_arrow),
                              ),
                          ],
                        ),
                        Text(
                          _isRecording
                              ? 'Recording on this device…'
                              : (_voiceNotePath == null
                                    ? 'Optional audio evidence is saved on this device.'
                                    : 'Voice note recorded and saved locally.'),
                          style: const TextStyle(
                            color: MMSColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionHeading(context, 'BEFORE PHOTO'),
                      const SizedBox(height: 10),
                      AspectRatio(
                        aspectRatio: 16 / 10,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _photoPath == null
                              ? _photoPlaceholder(
                                  'Your site photo will appear here.',
                                )
                              : Image.file(
                                  File(_photoPath!),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      _photoPlaceholder(
                                        'Unable to display this photo.',
                                      ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _isCapturing || _isLocating || _isSubmitting
                            ? null
                            : () => _capturePhoto(),
                        icon: _isCapturing
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.camera_alt_outlined),
                        label: Text(
                          _photoPath == null
                              ? 'Capture Site Photo'
                              : 'Retake Site Photo',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MMSColors.navy,
                          minimumSize: const Size.fromHeight(48),
                          side: const BorderSide(color: MMSColors.navy),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionHeading(context, 'AFTER PHOTO'),
                      const SizedBox(height: 10),
                      AspectRatio(
                        aspectRatio: 16 / 10,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _afterPhotoPath == null
                              ? _photoPlaceholder(
                                  'Your after-work photo will appear here.',
                                )
                              : Image.file(
                                  File(_afterPhotoPath!),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      _photoPlaceholder(
                                        'Unable to display this photo.',
                                      ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _isCapturing || _isLocating || _isSubmitting
                            ? null
                            : () => _capturePhoto(after: true),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(
                          _afterPhotoPath == null
                              ? 'Capture After Photo'
                              : 'Retake After Photo',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _locationCard(),
                const SizedBox(height: 12),
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHeading(context, 'REPORT DETAILS'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_outlined,
                            size: 19,
                            color: MMSColors.navy,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _formatDateTime(_capturedAt ?? DateTime.now()),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: MMSColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _descriptionController,
                        enabled: !_isSubmitting,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 1000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Work description (required)',
                          hintText: 'Describe the site work or observations',
                          alignLabelWithHint: true,
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final tasks = context
                              .read<AppState>()
                              .tasksForProject(project.id);
                          if (tasks.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 10),
                              child: Text(
                                'No planned task is available to link. Add project tasks in Planning first.',
                                style: TextStyle(
                                  color: MMSColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            );
                          }
                          final selected =
                              tasks.any((task) => task.id == _taskId)
                              ? _taskId
                              : null;
                          return Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: DropdownButtonFormField<String>(
                              initialValue: selected,
                              decoration: const InputDecoration(
                                labelText: 'Linked planned task (optional)',
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: null,
                                  child: Text('No task selected'),
                                ),
                                ...tasks.map(
                                  (task) => DropdownMenuItem(
                                    value: task.id,
                                    child: Text(
                                      '${task.wbsCode} • ${task.name}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: _isSubmitting
                                  ? null
                                  : (value) => setState(() => _taskId = value),
                            ),
                          );
                        },
                      ),
                      if (_taskId != null)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _markTaskComplete,
                          onChanged: _isSubmitting
                              ? null
                              : (value) => setState(
                                  () => _markTaskComplete = value ?? false,
                                ),
                          title: const Text(
                            'Mark this task complete after approval',
                            style: TextStyle(fontSize: 13),
                          ),
                          subtitle: const Text(
                            'Task progress updates only when this report is published.',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        project.siteRadiusMeters == null
                            ? 'Project radius validation is not configured.'
                            : 'GPS will be checked against the configured ${project.siteRadiusMeters!.round()} m project radius.',
                        style: const TextStyle(
                          color: MMSColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed:
                        _isSubmitting ||
                            _isCapturing ||
                            _isLocating ||
                            _isRecording ||
                            _voiceBusy
                        ? null
                        : () => _submitReport(project),
                    icon: _isSubmitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_outlined),
                    label: const Text('Save Site Report Locally'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: MMSColors.textSecondary,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _photoPlaceholder(String message) {
    return Container(
      color: MMSColors.background,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.add_a_photo_outlined,
            size: 36,
            color: MMSColors.navy,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: MMSColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationCard() {
    final position = _position;
    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(context, 'LOCATION'),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                position == null
                    ? Icons.location_searching_outlined
                    : Icons.check_circle_outline,
                color: position == null ? MMSColors.navy : MMSColors.success,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  position == null
                      ? 'Location not captured'
                      : 'Location Captured ✓',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: position == null
                        ? MMSColors.textPrimary
                        : MMSColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_isLocating)
                const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (position != null) ...[
            _coordinateRow('Latitude', position.latitude),
            const SizedBox(height: 4),
            _coordinateRow('Longitude', position.longitude),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _viewLocation,
                icon: const Icon(Icons.map_outlined),
                label: const Text('View Location'),
              ),
            ),
          ] else
            Text(
              _locationError ??
                  (_photoPath == null
                      ? 'GPS is captured automatically after taking the site '
                            'photo.'
                      : 'GPS location is required to submit this report.'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: _locationError == null
                    ? MMSColors.textSecondary
                    : MMSColors.danger,
                height: 1.4,
              ),
            ),
          if (position == null && !_isLocating) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _captureLocation,
              icon: const Icon(Icons.my_location_outlined),
              label: Text(
                _locationError == null ? 'Capture Location' : 'Retry Location',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _coordinateRow(String label, double value) {
    return Row(
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: MMSColors.textSecondary),
          ),
        ),
        SelectableText(
          value.toStringAsFixed(6),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: MMSColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MMSColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MMSColors.border.withValues(alpha: 0.75)),
      ),
      child: child,
    );
  }

  String _formatDateTime(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = date.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${local.day.toString().padLeft(2, '0')} '
        '${months[local.month - 1]} ${local.year} • '
        '$hour:$minute $period';
  }
}
