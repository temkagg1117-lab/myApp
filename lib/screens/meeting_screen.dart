import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../services/meeting_transcription_service.dart';
import '../services/recording_service.dart';

/// Turns an existing meeting recording or a newly recorded audio clip into
/// an editable transcript and meeting minutes, then uses existing SQLite/TTS.
class MeetingScreen extends StatefulWidget {
  const MeetingScreen({super.key, required this.transcription, required this.recorder,
    required this.onSave, required this.onOpenEditor, required this.onPlay,
    this.initialPath});
  final MeetingTranscriptionService transcription;
  final RecordingService recorder;
  final String? initialPath;
  final Future<void> Function(String title, String text) onSave;
  final void Function(String title, String text) onOpenEditor;
  final Future<void> Function(String title, String text) onPlay;

  @override State<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends State<MeetingScreen> {
  final _title = TextEditingController();
  final _clean = TextEditingController();
  final _minutes = TextEditingController();
  Timer? _timer;
  String? _path;
  String _raw = '';
  String? _warning;
  String? _error;
  String _language = 'mn';
  int _view = 1; // 0 original, 1 cleaned, 2 meeting minutes
  bool _recordConsent = false;
  bool _uploadConsent = false;
  bool _busy = false;
  bool _saving = false;

  @override void initState() {
    super.initState();
    _title.text = 'Хурлын тэмдэглэл — ${DateTime.now().toIso8601String().split('T').first}';
    _path = widget.initialPath;
    widget.recorder.addListener(_refresh);
  }

  void _refresh() { if (mounted) setState(() {}); }
  @override void dispose() {
    _timer?.cancel();
    if (widget.recorder.recording) unawaited(widget.recorder.stop().then((_) {}));
    widget.recorder.removeListener(_refresh);
    _title.dispose();
    _clean.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _chooseAudio() async {
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'm4a', 'mp4', 'wav', 'webm', 'mpeg', 'mpga']);
      if (!mounted || selection == null || selection.files.isEmpty) return;
      final path = selection.files.single.path;
      if (path == null) { _message('Файлын локал зам олдсонгүй. Төхөөрөмждөө татаж аваад дахин сонгоно уу.'); return; }
      setState(() { _path = path; _uploadConsent = false; _error = null; _warning = null; _raw = ''; _clean.clear(); _minutes.clear(); });
    } catch (e) { _message('Файл сонгох үед алдаа: $e'); }
  }

  Future<void> _recordToggle() async {
    if (widget.recorder.recording) {
      final path = await widget.recorder.stop();
      _timer?.cancel();
      if (mounted && path != null) setState(() {
        _path = path; _raw = ''; _clean.clear(); _minutes.clear();
      });
      return;
    }
    if (!_recordConsent) { _message('Бичлэг хийх зөвшөөрлийн нүдийг сонгоно уу.'); return; }
    final started = await widget.recorder.start();
    if (!mounted) return;
    if (!started) { _message(widget.recorder.error ?? 'Бичлэг эхэлсэнгүй.'); return; }
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    setState(() { _error = null; _path = null; _uploadConsent = false; _raw = ''; _clean.clear(); _minutes.clear(); });
  }

  Future<void> _transcribe() async {
    final path = _path;
    if (path == null || widget.recorder.recording) { _message('Эхлээд аудио файл сонгох эсвэл бичлэгээ дуусгана уу.'); return; }
    setState(() { _busy = true; _error = null; _warning = null; });
    try {
      final result = await widget.transcription.transcribe(
        filePath: path, explicitConsent: _uploadConsent, language: _language);
      if (!mounted) return;
      setState(() {
        _raw = result.rawText;
        _clean.text = result.cleanText;
        _minutes.text = result.minutesText;
        _warning = result.warning;
        _view = 1;
      });
      _message(result.warning == null ? 'Бичлэгийг текст болгож, цэгцэллээ.' : 'Эх текст танигдсан. Цэгцлэлтийн анхааруулгыг уншина уу.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  String get _activeText => switch (_view) {
    0 => _raw,
    2 => _minutes.text,
    _ => _clean.text,
  };

  Future<void> _save() async {
    if (_activeText.trim().isEmpty) { _message('Хадгалах текст алга.'); return; }
    setState(() => _saving = true);
    try {
      await widget.onSave(_title.text.trim(), _activeText.trim());
      _message('Хурлын текст SQLite сангийн Library хэсэгт хадгалагдлаа.');
    } catch (e) { _message('Хадгалж чадсангүй: $e'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  @override Widget build(BuildContext context) {
    final isRecording = widget.recorder.recording;
    final seconds = widget.recorder.elapsed.inSeconds;
    return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 42), child:
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Хурлын бичлэг → Текст',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 7),
        const Text('Бэлэн аудио оруулах эсвэл шинээр бичих → яриаг таних → цэгцлэх → хадгалах → уншуулах.'),
        const SizedBox(height: 16),
        TextField(controller: _title, decoration: const InputDecoration(
          labelText: 'Хурлын нэр', prefixIcon: Icon(Icons.edit_note_outlined))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
          ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.audio_file_outlined),
            title: Text(_path == null ? 'Аудио файл сонгоогүй' : p.basename(_path!),
              maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: const Text('MP3, M4A, MP4, WAV, WEBM · 24 MB хүртэл')),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: _busy || isRecording ? null : _chooseAudio,
            icon: const Icon(Icons.upload_file), label: const Text('Бэлэн хурлын бичлэг сонгох'))),
          const SizedBox(height: 8),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: _recordConsent,
            onChanged: _busy || isRecording ? null : (v) => setState(() => _recordConsent = v ?? false),
            title: const Text('Хурлын бичлэг хийх зөвшөөрөл авсан'),
            subtitle: const Text('Шинээр бичсэн аудио эхлээд утсан дээр хадгалагдана.')),
          SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
            onPressed: _busy ? null : _recordToggle,
            icon: Icon(isRecording ? Icons.stop_circle_outlined : Icons.mic_none),
            label: Text(isRecording ? 'Бичлэг дуусгах · ${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}' : 'Хурлыг шинээр бичих'))),
        ]))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(value: _language,
          decoration: const InputDecoration(labelText: 'Бичлэгийн хэл'),
          items: const [
            DropdownMenuItem(value: 'mn', child: Text('Монгол')),
            DropdownMenuItem(value: 'en', child: Text('Англи')),
            DropdownMenuItem(value: 'auto', child: Text('Автоматаар таних')),
          ], onChanged: _busy ? null : (value) => setState(() => _language = value ?? 'mn')),
        const SizedBox(height: 10),
        CheckboxListTile(value: _uploadConsent, contentPadding: EdgeInsets.zero,
          onChanged: _busy ? null : (v) => setState(() => _uploadConsent = v ?? false),
          title: const Text('Аудиог Windows компьютер дээр локал боловсруулахаар илгээхийг зөвшөөрч байна'),
          subtitle: const Text('USB холболтоор Windows дээрх faster-whisper загвар боловсруулна. Гаднын Speech API ашиглахгүй. Оролцогчдын зөвшөөрлийг авна уу.'),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(onPressed: _busy || isRecording || _path == null || !_uploadConsent ? null : _transcribe,
          icon: const Icon(Icons.auto_awesome), label: const Text('Текст болгох, цэгцлэх')),
        if (_busy) ...[
          const SizedBox(height: 12), const LinearProgressIndicator(),
          const SizedBox(height: 6),
          const Text('Windows компьютер дээр локал Whisper яриа таньж байна. CPU-ээс хамаарч хэдэн минут шаардагдаж болно...'),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Card(color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(padding: const EdgeInsets.all(14), child: Text(_error!))),
        ],
        if (_warning != null) ...[
          const SizedBox(height: 12),
          Card(child: ListTile(leading: const Icon(Icons.warning_amber, color: Colors.orange),
            title: Text(_warning!))),
        ],
        if (_raw.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Танигдсан бичвэр', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final choice in [(0, 'Эх текст'), (1, 'Цэгцэлсэн'), (2, 'Хурлын тэмдэглэл')])
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
                label: Text(choice.$2), selected: _view == choice.$1,
                onSelected: (_) => setState(() => _view = choice.$1))),
          ])),
          const SizedBox(height: 10),
          if (_view == 0) Card(child: Padding(padding: const EdgeInsets.all(14),
            child: SelectableText(_raw)))
          else TextField(controller: _view == 1 ? _clean : _minutes,
            minLines: 9, maxLines: 20, keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              helperText: 'Нэр, тоо, огноо, шийдвэрийг эх бичлэгтэй тулгаж шалгана уу.',
              helperMaxLines: 2,
              hintText: _view == 2 ? 'Хурлын тэмдэглэл үүсээгүй.' : 'Цэгцэлсэн текст')),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _activeText.trim().isEmpty ? null :
            () => widget.onOpenEditor(_title.text, _activeText),
            icon: const Icon(Icons.edit_outlined), label: const Text('Текст editor-д нээх')),
          const SizedBox(height: 7),
          FilledButton.icon(onPressed: _activeText.trim().isEmpty ? null :
            () => widget.onPlay(_title.text, _activeText),
            icon: const Icon(Icons.volume_up_outlined), label: const Text('Дуугаар уншуулах (TTS)')),
          const SizedBox(height: 7),
          OutlinedButton.icon(onPressed: _saving || _activeText.trim().isEmpty ? null : _save,
            icon: const Icon(Icons.save_outlined), label: const Text('Миний санд хадгалах (SQLite)')),
        ],
        const SizedBox(height: 12),
        const Text('Тайлбар: Яриа таних нь Windows компьютер дээрх faster-whisper загвараар хийгдэнэ. '
          'Анхны загвар таталтад интернэт хэрэгтэй, дараа нь API төлбөргүй. '
          'TTS нь утасны суулгасан хоолойг ашиглана. Текстийг заавал шалгана.',
          style: TextStyle(color: Colors.grey, fontSize: 12)),
      ]));
  }
}
