import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// Local user-scoped recordings. Does not upload without a separate AI consent.
class RecordingService extends ChangeNotifier {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  bool recording = false;
  bool playing = false;
  String? lastPath;
  String? error;
  DateTime? _began;
  String? _uid;
  Duration get elapsed => _began == null ? Duration.zero : DateTime.now().difference(_began!);

  RecordingService() {
    _player.playerStateStream.listen((state) {
      playing = state.playing && state.processingState != ProcessingState.completed;
      notifyListeners();
    });
  }

  Future<Directory> _recordDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final suffix = _uid == null ? 'guest' : 'user_$_uid';
    final directory = Directory('${base.path}/voiceflow_recordings_$suffix');
    if (!directory.existsSync()) await directory.create(recursive: true);
    return directory;
  }

  Future<void> bindAccount(String? uid) async {
    await _player.stop();
    if (recording) await stop();
    _uid = uid;
    await load();
  }

  Future<void> load() async {
    final directory = await _recordDirectory();
    final audioFiles = directory.listSync().whereType<File>()
      .where((file) => file.path.toLowerCase().endsWith('.m4a')).toList()
      ..sort((a,b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    lastPath = audioFiles.isEmpty ? null : audioFiles.first.path;
    notifyListeners();
  }

  Future<bool> start() async {
    try {
      if (!await _recorder.hasPermission()) {
        error = 'Микрофоны зөвшөөрөл олгоно уу.'; notifyListeners(); return false;
      }
      await _player.stop();
      final directory = await _recordDirectory();
      final path = '${directory.path}/my_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      recording = true; _began = DateTime.now(); error = null;
      notifyListeners(); return true;
    } catch (e) { error = '$e'; notifyListeners(); return false; }
  }

  Future<String?> stop() async {
    try {
      final path = await _recorder.stop();
      recording = false; _began = null;
      if (path != null && await File(path).exists()) lastPath = path;
      notifyListeners(); return lastPath;
    } catch (e) { error = '$e'; recording = false; notifyListeners(); return null; }
  }

  Future<void> play() async {
    if (lastPath == null || !File(lastPath!).existsSync()) return;
    await _player.setFilePath(lastPath!);
    await _player.play();
  }

  Future<void> stopPlayback() async => _player.stop();

  Future<void> deleteRecording() async {
    await _player.stop();
    if (lastPath != null) {
      final file = File(lastPath!);
      if (await file.exists()) await file.delete();
    }
    await load(); // older recordings can be selected and deleted next
  }

  @override void dispose() { _recorder.dispose(); _player.dispose(); super.dispose(); }
}
