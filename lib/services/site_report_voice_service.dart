import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class SiteReportVoiceService {
  AudioRecorder? _recorder;
  AudioPlayer? _player;

  Future<bool> startRecording() async {
    final recorder = _recorder ??= AudioRecorder();
    if (!await recorder.hasPermission()) return false;
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}/site-note-${DateTime.now().microsecondsSinceEpoch}.m4a',
    );
    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: file.path,
    );
    return true;
  }

  Future<String?> stopRecording() async => _recorder?.stop();
  Future<void> play(String path) async {
    final player = _player ??= AudioPlayer();
    await player.setFilePath(path);
    await player.play();
  }

  Future<void> stopPlayback() async {
    await _player?.stop();
  }

  Future<void> dispose() async {
    await _recorder?.dispose();
    await _player?.dispose();
  }
}
