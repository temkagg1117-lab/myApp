import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme.dart';
import '../services/recording_service.dart';
import '../services/cloud_voice_service.dart';
import '../widgets/voice_widgets.dart';

class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key, required this.service, required this.cloudVoice,
    this.onTranscribeRecording});
  final RecordingService service;
  final CloudVoiceService cloudVoice;
  final VoidCallback? onTranscribeRecording;
  @override State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  bool consent = false;
  Timer? timer;
  static const example = 'Сайн байна уу. Би өнөөдөр өөрийн дуу хоолойг бичиж байна. '
      'Технологи бидний амьдралыг илүү хялбар болгодог.';

  @override void initState() {
    super.initState();
    widget.service.addListener(_refresh);
    widget.cloudVoice.addListener(_refresh);
  }
  void _refresh() { if (mounted) setState(() {}); }
  @override void dispose() {
    timer?.cancel();
    widget.service.removeListener(_refresh);
    widget.cloudVoice.removeListener(_refresh);
    super.dispose();
  }

  Future<void> recordToggle() async {
    if (widget.service.recording) { await widget.service.stop(); timer?.cancel(); }
    else {
      if (!consent) { _message('Эхлээд зөвшөөрлөө өгнө үү.'); return; }
      final ok = await widget.service.start();
      if (ok) { timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh()); }
      else { _message(widget.service.error ?? 'Бичлэг эхлүүлж чадсангүй.'); }
    }
  }
  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> createCloudVoice() async {
    final path = widget.service.lastPath;
    if (path == null) { _message('Эхлээд өөрийн хоолойг бичнэ үү.'); return; }
    if (!widget.cloudVoice.available) {
      _message('Firebase нэвтрэлт болон server API тохиргоо шаардлагатай.'); return;
    }
    final name = TextEditingController(text: 'Миний хоолой');
    var permission = false;
    final accepted = await showDialog<bool>(context: context,
      builder: (ctx) => StatefulBuilder(builder: (context, rebuild) => AlertDialog(
        title: const Text('AI хоолой үүсгэх'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Хоолойн нэр')),
          CheckboxListTile(value: permission, onChanged: (value) => rebuild(() => permission = value ?? false),
            title: const Text('Энэ бичлэг зөвхөн миний хоолой бөгөөд AI үйлчилгээ рүү илгээхийг зөвшөөрч байна.')),
          const Text('AI provider таны бичлэгийг өөрийн бодлогын дагуу боловсруулна. '
            'Дараа нь профайлаа устгах боломжтой.', style: TextStyle(fontSize: 12)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
          FilledButton(onPressed: permission && name.text.trim().isNotEmpty
            ? () => Navigator.pop(ctx, true) : null, child: const Text('Илгээх'))],
      )));
    if (accepted != true) { name.dispose(); return; }
    final selectedName = name.text.trim();
    name.dispose();
    final ok = await widget.cloudVoice.create(
      filePath: path, name: selectedName, explicitConsent: true);
    if (mounted) _message(ok ? 'AI хоолой үүслээ. Текст editor-оос сонгож болно.'
        : widget.cloudVoice.error ?? 'AI хоолой үүсгэж чадсангүй.');
  }

  Future<void> deleteCloudVoice(CloudVoiceProfile voice) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('AI хоолой устгах уу?'),
      content: Text('“${voice.name}” профайл provider болон Firebase-с устгагдана.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Устгах'))]));
    if (confirmed != true) return;
    final ok = await widget.cloudVoice.delete(voice.id);
    if (mounted) _message(ok ? 'AI хоолой устгагдлаа.' : widget.cloudVoice.error ?? 'Устгаж чадсангүй.');
  }

  @override Widget build(BuildContext context) {
    final seconds = widget.service.elapsed.inSeconds;
    return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 40), child: Column(children: [
      const SizedBox(height: 12), const Center(child: VoiceLogo(size: 86)),
      const SizedBox(height: 16),
      Text('Миний дуу хоолой', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      const Text('Өөрийн дуу хоолойг утсан дээрээ бичиж, сонсож шалгаарай.', textAlign: TextAlign.center),
      const SizedBox(height: 22),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        const SectionHeading('Унших жишиг текст'),
        const SizedBox(height: 8), const Text(example), const SizedBox(height: 16),
        const AudioWave(height: 67),
      ]))),
      const SizedBox(height: 14),
      CheckboxListTile(value: consent, controlAffinity: ListTileControlAffinity.leading,
        onChanged: (v) => setState(() => consent = v ?? false),
        title: const Text('Би өөрийн дуу хоолойг бичихийг зөвшөөрч байна.'),
        subtitle: const Text('Бичлэг зөвхөн энэ төхөөрөмжид хадгалагдана. Cloud руу илгээхгүй.')),
      const SizedBox(height: 12),
      Text('${(seconds ~/ 60).toString().padLeft(2,'0')}:${(seconds % 60).toString().padLeft(2,'0')}',
        style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: recordToggle,
        icon: Icon(widget.service.recording ? Icons.stop : Icons.mic),
        label: Text(widget.service.recording ? 'Бичлэг дуусгах' : 'Бичлэг эхлүүлэх'))),
      if (widget.service.lastPath != null) ...[
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: widget.service.playing ? widget.service.stopPlayback : widget.service.play,
          icon: Icon(widget.service.playing ? Icons.stop : Icons.play_arrow),
          label: Text(widget.service.playing ? 'Зогсоох' : 'Бичлэг сонсох'))),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
          onPressed: widget.service.recording ? null : widget.onTranscribeRecording,
          icon: const Icon(Icons.text_snippet_outlined),
          label: const Text('Энэ бичлэгээс текст гаргах'))),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton.icon(onPressed: () async {
            await Share.shareXFiles([XFile(widget.service.lastPath!)], text: 'Миний VoiceFlow бичлэг');
          }, icon: const Icon(Icons.share_outlined), label: const Text('Хуваалцах')),
          TextButton.icon(onPressed: () async {
            final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
              title: const Text('Бичлэг устгах уу?'),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Устгах'))]));
            if (confirmed == true) await widget.service.deleteRecording();
          }, icon: const Icon(Icons.delete_outline), label: const Text('Устгах')),
        ]),
      ],
      const SizedBox(height: 14),
      Card(child: Column(children: [
        const ListTile(leading: Icon(Icons.security, color: VFColors.mint),
          title: Text('AI Voice Cloning'),
          subtitle: Text('Firebase аккаунт, тусдаа server болон үйлчилгээний API эрхээр ажиллана. '
            'Монгол хэлний AI дуу хоолойн чанар үйлчилгээний дэмжлэгээс хамаарна.')),
        if (widget.cloudVoice.available) ...[
          Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity,
            child: FilledButton.icon(onPressed: widget.cloudVoice.busy || widget.service.lastPath == null
              ? null : createCloudVoice,
              icon: const Icon(Icons.auto_awesome), label: const Text('AI хоолой үүсгэх')))),
          TextButton.icon(onPressed: widget.cloudVoice.busy ? null : widget.cloudVoice.refresh,
            icon: const Icon(Icons.refresh), label: const Text('Cloud хоолойнуудыг шинэчлэх')),
          for (final voice in widget.cloudVoice.profiles)
            ListTile(leading: const Icon(Icons.record_voice_over_outlined),
              title: Text(voice.name), subtitle: const Text('AI voice profile'),
              trailing: IconButton(icon: const Icon(Icons.delete_outline),
                onPressed: () => deleteCloudVoice(voice))),
        ] else const Padding(padding: EdgeInsets.all(12), child:
          Text('Cloud Voice идэвхгүй: README-ийн server тохиргоог хийгээд Firebase-р нэвтэрнэ үү.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))),
      ])),
    ]));
  }
}
