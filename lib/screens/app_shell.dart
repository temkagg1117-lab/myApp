import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:just_audio/just_audio.dart';
import '../services/cloud_voice_service.dart';
import '../core/theme.dart';
import '../models/document.dart';
import '../services/auth_service.dart';
import '../services/history_service.dart';
import '../services/import_service.dart';
import '../services/library_service.dart';
import '../services/meeting_transcription_service.dart';
import '../services/recording_service.dart';
import '../services/tts_service.dart';
import '../widgets/voice_widgets.dart';
import 'auth_screen.dart';
import 'recording_screen.dart';
import 'meeting_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.library, required this.tts,
    required this.history, required this.auth, required this.recorder, required this.cloudVoice,
    required this.imports, required this.meetingTranscription,
    required this.mode, required this.onThemeChanged});
  final LibraryService library;
  final TtsService tts;
  final HistoryService history;
  final AuthService auth;
  final RecordingService recorder;
  final CloudVoiceService cloudVoice;
  final ImportService imports;
  final MeetingTranscriptionService meetingTranscription;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onThemeChanged;
  @override State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int tab = 0;
  String search = '';
  String filter = 'Бүгд';
  String currentSource = 'text';
  String? meetingInitialPath;
  String? editingId;
  String? selectedDocId;
  String selectedTitle = '';
  String selectedText = '';
  final titleController = TextEditingController();
  final textController = TextEditingController();
  final categoryController = TextEditingController(text: 'Ерөнхий');
  final cloudPlayer = AudioPlayer();
  String? generatedAudioPath;
  CloudVoiceProfile? selectedCloudVoice;

  @override void initState() {
    super.initState();
    widget.tts.addListener(_refresh);
    widget.library.addListener(_refresh);
    widget.history.addListener(_refresh);
    widget.auth.addListener(_refresh);
    widget.cloudVoice.addListener(_refresh);
    textController.addListener(_refresh);
  }
  void _refresh() { if (mounted) setState(() {}); }
  @override void dispose() {
    widget.tts.removeListener(_refresh);
    widget.library.removeListener(_refresh);
    widget.history.removeListener(_refresh);
    widget.auth.removeListener(_refresh);
    widget.cloudVoice.removeListener(_refresh);
    textController.removeListener(_refresh);
    titleController.dispose(); textController.dispose(); categoryController.dispose();
    cloudPlayer.dispose();
    super.dispose();
  }

  void toast(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }
  void navigate(int dest) { setState(() => tab = dest); }
  Widget scroll(Widget child) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 42), child: child);
  Widget panel(Widget child, {EdgeInsets padding = const EdgeInsets.all(16)}) =>
    Card(margin: EdgeInsets.zero, child: Padding(padding: padding, child: child));

  void openEditor({VoiceDocument? document, ImportedText? imported}) {
    editingId = document?.id;
    currentSource = document?.source ?? imported?.source ?? 'text';
    titleController.text = document?.title ?? imported?.name ?? 'Миний шинэ бичвэр';
    textController.text = document?.text ?? imported?.text ?? '';
    categoryController.text = document?.category ?? 'Ерөнхий';
    navigate(4);
    if (imported?.warning != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => toast(imported!.warning!));
    }
  }

  Future<void> importDocument() async {
    try {
      final imported = await widget.imports.pickDocument();
      if (imported != null && mounted) openEditor(imported: imported);
    } catch (e) { toast('Файл импортлох үед: $e'); }
  }
  Future<void> scan({required bool camera}) async {
    try {
      final imported = await widget.imports.scanImage(camera: camera);
      if (imported != null && mounted) openEditor(imported: imported);
    } catch (e) { toast('Зураг таних үед: $e'); }
  }

  Future<void> play(String title, String content, {VoiceDocument? doc, int from = 0}) async {
    selectedTitle = title;
    selectedText = content;
    selectedDocId = doc?.id;
    navigate(5);
    final ok = await widget.tts.speak(content, from: from);
    if (ok) { await widget.history.record(title, content); }
    else { toast(widget.tts.error ?? 'Текст уншуулахад алдаа гарлаа.'); }
  }
  Future<void> saveCursor() async {
    if (selectedDocId != null) {
      await widget.library.updatePosition(selectedDocId!, widget.tts.cursor);
    }
  }

  void showCreate() => showModalBottomSheet<void>(context: context, showDragHandle: true,
    builder: (sheet) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SectionHeading('Шинээр үүсгэх'),
        ListTile(leading: const Icon(Icons.text_fields), title: const Text('Текст оруулах'),
          subtitle: const Text('Шинээр бичих эсвэл хуулсан текст'),
          onTap: () { Navigator.pop(sheet); openEditor(); }),
        ListTile(leading: const Icon(Icons.picture_as_pdf_outlined), title: const Text('PDF / TXT файл'),
          subtitle: const Text('Файлаас текст ялгах'),
          onTap: () { Navigator.pop(sheet); importDocument(); }),
        ListTile(leading: const Icon(Icons.document_scanner_outlined), title: const Text('Камераар текст таних'),
          onTap: () { Navigator.pop(sheet); scan(camera: true); }),
        ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Зургийн цомгоос'),
          onTap: () { Navigator.pop(sheet); scan(camera: false); }),
        ListTile(leading: const Icon(Icons.record_voice_over_outlined),
          title: const Text('Хурлын бичлэг → Текст'),
          subtitle: const Text('MP3/M4A, яриа таних, тэмдэглэл гаргах'),
          onTap: () { Navigator.pop(sheet); meetingInitialPath = null; navigate(9); }),
        ListTile(leading: const Icon(Icons.mic_none), title: const Text('Миний хоолой'),
          onTap: () { Navigator.pop(sheet); navigate(2); }),
      ]))));

  @override Widget build(BuildContext context) {
    final names = ['Нүүр', 'Миний сан', 'Миний хоолой', 'Профайл',
      'Текст → Дуу', 'Аудио тоглуулагч', 'Сонссон түүх', 'Тохиргоо', 'AI Аудио',
      'Хурлын бичлэг → Текст'];
    return Scaffold(
      appBar: AppBar(
        title: tab == 0 ? const Row(mainAxisSize: MainAxisSize.min, children: [
          VoiceLogo(size: 32), SizedBox(width: 10), Text('VoiceFlow AI',
            style: TextStyle(fontWeight: FontWeight.bold))]) : Text(names[tab]),
        actions: [
          if (tab == 0) IconButton(tooltip: 'Профайл', onPressed: () => navigate(3),
            icon: const Icon(Icons.account_circle_outlined)),
          if (tab > 3) IconButton(tooltip: 'Нүүр', onPressed: () => navigate(0),
            icon: const Icon(Icons.home_outlined)),
        ],
      ),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: switch (tab) {
          0 => home(), 1 => libraryPage(),
          2 => RecordingScreen(service: widget.recorder, cloudVoice: widget.cloudVoice,
            onTranscribeRecording: () { meetingInitialPath = widget.recorder.lastPath; navigate(9); }),
          3 => profilePage(), 4 => editorPage(),
          5 => playerPage(), 6 => historyPage(), 7 => settingsPage(),
          8 => cloudPlayerPage(),
          9 => MeetingScreen(transcription: widget.meetingTranscription,
            recorder: widget.recorder, initialPath: meetingInitialPath,
            onSave: (title, content) async {
              await widget.library.add(title, content, source: 'audio', category: 'Хурлын тэмдэглэл');
            },
            onOpenEditor: (title, content) {
              openEditor(imported: ImportedText(name: title, text: content, source: 'audio'));
              categoryController.text = 'Хурлын тэмдэглэл';
            },
            onPlay: (title, content) => play(title, content)),
          _ => home(),
        },
      ))),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: tab < 4 ? FloatingActionButton(
        tooltip: 'Шинээр үүсгэх', onPressed: showCreate,
        backgroundColor: VFColors.primary, foregroundColor: Colors.white,
        shape: const CircleBorder(), child: const Icon(Icons.add, size: 30)) : null,
      bottomNavigationBar: tab < 4 ? NavigationBar(
        height: 76, selectedIndex: tab, onDestinationSelected: navigate,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Нүүр'),
          NavigationDestination(icon: Icon(Icons.library_books_outlined), selectedIcon: Icon(Icons.library_books), label: 'Миний сан'),
          NavigationDestination(icon: Icon(Icons.mic_none), selectedIcon: Icon(Icons.mic), label: 'Миний хоолой'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Профайл'),
        ]) : null,
    );
  }

  Widget home() {
    final latest = widget.library.documents.take(3).toList();
    final recent = widget.history.items;
    return scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Өдрийн мэнд! 👋', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text(widget.auth.user?.displayName == null ? 'Унших биш, сонсож суралц.'
          : '${widget.auth.user!.displayName}, тавтай морил!',
        style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 22),
      Container(width: double.infinity, padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [Color(0xFF7054D5), Color(0xFF9373F8)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.graphic_eq_rounded, size: 48, color: Colors.white),
          const SizedBox(height: 12),
          const Text('Текстээ дуу\nхоолой болго', style: TextStyle(
            fontSize: 27, color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8), const Text('Хичээл, ном, бичвэрээ хүссэн үедээ сонсоорой.',
            style: TextStyle(color: Colors.white)),
          const SizedBox(height: 16), FilledButton.icon(
            onPressed: () => openEditor(), icon: const Icon(Icons.add),
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: VFColors.primary),
            label: const Text('Шинээр үүсгэх')),
        ])),
      const SizedBox(height: 22), const SectionHeading('Хурдан үйлдэл'),
      const SizedBox(height: 8), GridView.count(crossAxisCount: 2, shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, mainAxisSpacing: 12,
        childAspectRatio: 1.65, children: [
          quick(Icons.text_fields, 'Текст оруулах', () => openEditor()),
          quick(Icons.picture_as_pdf_outlined, 'PDF / TXT', importDocument),
          quick(Icons.document_scanner_outlined, 'OCR Зураг', () => scan(camera: true)),
          quick(Icons.record_voice_over_outlined, 'Хурлын бичлэг', () {
            meetingInitialPath = null; navigate(9); }),
        ]),
      const SizedBox(height: 22), const SectionHeading('Сонсож үргэлжлүүлэх'),
      const SizedBox(height: 8),
      if (recent.isEmpty) panel(const ListTile(leading: Icon(Icons.headphones, color: VFColors.lavender),
        title: Text('Сонссон материал одоогоор алга.'),
        subtitle: Text('Текст оруулаад эхний удаа сонсоорой.')))
      else panel(ListTile(leading: const Icon(Icons.play_circle_fill, size: 38, color: VFColors.primary),
        title: Text(recent.first.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: const Text('Сонссон түүхээс үргэлжлүүлэх'),
        onTap: () => play(recent.first.title, recent.first.text))),
      const SizedBox(height: 22),
      Row(children: [const Expanded(child: SectionHeading('Сүүлд хадгалсан')),
        TextButton(onPressed: () => navigate(1), child: const Text('Бүгдийг харах'))]),
      if (latest.isEmpty) panel(const Text('Миний санд материал алга. Файл эсвэл текст оруулна уу.')),
      ...latest.map(documentTile),
      const SizedBox(height: 22),
      panel(Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        stat('${widget.library.documents.length}', 'Материал'),
        stat('${widget.history.items.length}', 'Сонссон'),
        stat('${widget.library.documents.where((d) => d.favorite).length}', 'Дуртай'),
      ])),
    ]));
  }

  Widget stat(String count, String label) => Column(children: [
    Text(count, style: const TextStyle(fontSize: 24, color: VFColors.lavender, fontWeight: FontWeight.bold)),
    Text(label, style: const TextStyle(fontSize: 12)),
  ]);

  Widget quick(IconData icon, String title, VoidCallback onTap) => Card(
    margin: EdgeInsets.zero, child: InkWell(borderRadius: BorderRadius.circular(20), onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(14), child: Column(
        mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: VFColors.lavender, size: 30), const SizedBox(height: 7),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]))));

  Widget documentTile(VoiceDocument doc) => Padding(padding: const EdgeInsets.only(bottom: 10),
    child: panel(ListTile(contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(backgroundColor: VFColors.elevated,
        child: Icon(doc.source == 'pdf' ? Icons.picture_as_pdf :
          doc.source == 'image' ? Icons.image_outlined :
          doc.source == 'audio' ? Icons.record_voice_over_outlined : Icons.description_outlined,
          color: VFColors.lavender)),
      title: Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${doc.category} · ${doc.text.length} тэмдэгт · ${doc.source.toUpperCase()}'),
      onTap: () => openEditor(document: doc),
      trailing: PopupMenuButton<String>(
        onSelected: (value) async {
          if (value == 'play') await play(doc.title, doc.text, doc: doc, from: doc.lastPosition);
          if (value == 'edit') openEditor(document: doc);
          if (value == 'favorite') await widget.library.toggleFavorite(doc.id);
          if (value == 'delete') await confirmDelete(doc);
        },
        itemBuilder: (ctx) => [
          const PopupMenuItem(value: 'play', child: Text('Сонсох')),
          const PopupMenuItem(value: 'edit', child: Text('Засварлах')),
          PopupMenuItem(value: 'favorite', child: Text(doc.favorite ? 'Дуртайгаас хасах' : 'Дуртайд нэмэх')),
          const PopupMenuItem(value: 'delete', child: Text('Устгах')),
        ]))));

  Future<void> confirmDelete(VoiceDocument doc) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Материал устгах уу?'),
      content: Text('“${doc.title}” материалыг устгана. Буцаах боломжгүй.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Устгах'))]));
    if (confirm == true) await widget.library.delete(doc.id);
  }

  Widget libraryPage() {
    final docs = widget.library.documents.where((d) {
      final matchesFilter = filter == 'Бүгд' ||
        (filter == 'Дуртай' && d.favorite) ||
        (filter == 'PDF' && d.source == 'pdf') ||
        (filter == 'Зураг' && d.source == 'image') ||
        (filter == 'Аудио' && d.source == 'audio') ||
        (filter == 'Текст' && (d.source == 'text' || d.source == 'txt'));
      return matchesFilter && (d.title.toLowerCase().contains(search.toLowerCase()) ||
        d.text.toLowerCase().contains(search.toLowerCase()) ||
        d.category.toLowerCase().contains(search.toLowerCase()));
    }).toList();
    return scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Миний сан', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 14),
      TextField(onChanged: (v) => setState(() => search = v),
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Нэр, текст, ангиллаар хайх...')),
      const SizedBox(height: 12),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final f in ['Бүгд', 'Текст', 'PDF', 'Зураг', 'Аудио', 'Дуртай'])
          Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
            label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f))),
      ])),
      const SizedBox(height: 14), Text('${docs.length} материал'),
      const SizedBox(height: 12),
      if (docs.isEmpty) panel(const Padding(padding: EdgeInsets.symmetric(vertical: 24), child:
        Center(child: Text('Материал олдсонгүй. Шинэ материал нэмнэ үү.')))),
      ...docs.map(documentTile),
    ]));
  }

  Future<void> saveDocument() async {
    if (textController.text.trim().isEmpty) { toast('Хадгалах текст оруулна уу.'); return; }
    try {
      if (editingId == null) {
        final document = await widget.library.add(titleController.text, textController.text,
          category: categoryController.text.trim().isEmpty ? 'Ерөнхий' : categoryController.text.trim(),
          source: currentSource);
        editingId = document.id;
        toast('Материал амжилттай хадгалагдлаа.');
      } else {
        await widget.library.update(editingId!, titleController.text, textController.text,
          category: categoryController.text.trim().isEmpty ? 'Ерөнхий' : categoryController.text.trim(),
          source: currentSource);
        toast('Материал шинэчлэгдлээ.');
      }
    } catch (e) { toast('Хадгалах үед: $e'); }
  }

  Widget editorPage() {
    final count = textController.text.trim().isEmpty ? 0 :
      textController.text.trim().split(RegExp(r'\s+')).length;
    return scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeading('Бичвэрийн нэр'),
      TextField(controller: titleController, textCapitalization: TextCapitalization.sentences),
      const SizedBox(height: 14),
      const SectionHeading('Ангилал'), TextField(controller: categoryController,
        decoration: const InputDecoration(hintText: 'Жишээ: Үйлдлийн систем')),
      const SizedBox(height: 14),
      Row(children: [const Expanded(child: SectionHeading('Текст оруулах')),
        TextButton.icon(onPressed: importDocument, icon: const Icon(Icons.upload_file), label: const Text('Файл'))]),
      TextField(controller: textController, minLines: 7, maxLines: 16,
        decoration: const InputDecoration(hintText: 'Энд бичвэрээ оруулна уу...')),
      const SizedBox(height: 8),
      Text('$count үг · ${textController.text.length} тэмдэгт',
        style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 14),
      const SectionHeading('Хэл сонгох'),
      SegmentedButton<String>(segments: const [
        ButtonSegment(value: 'mn-MN', label: Text('Монгол')),
        ButtonSegment(value: 'en-US', label: Text('English')),
      ], selected: {widget.tts.language}, onSelectionChanged: (s) async {
        await widget.tts.setLanguage(s.first);
        if (!widget.tts.languageAvailable) toast('${s.first} хэлний TTS хоолой байхгүй.');
      }),
      const SizedBox(height: 10),
      if (!widget.tts.languageAvailable) const Card(child: ListTile(
        leading: Icon(Icons.warning_amber, color: Colors.orange),
        title: Text('Сонгосон хэлний TTS хоолой төхөөрөмж дээр суусан байх шаардлагатай.'))),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.record_voice_over_outlined),
        title: Text(widget.tts.selectedVoice?['name'] ?? 'Төхөөрөмжийн үндсэн хоолой'),
        subtitle: Text('${widget.tts.voices.length} боломжтой хоолой'),
        trailing: const Icon(Icons.chevron_right), onTap: chooseVoice),
      Text('Унших хурд: ${widget.tts.speed.toStringAsFixed(1)}x'),
      Slider(value: widget.tts.speed, min: 0.5, max: 2, divisions: 6, onChanged: widget.tts.setSpeed),
      Text('Дууны өнгө: ${widget.tts.pitch.toStringAsFixed(1)}'),
      Slider(value: widget.tts.pitch, min: 0.5, max: 2, divisions: 6, onChanged: widget.tts.setPitch),
      const SizedBox(height: 14),
      if (widget.cloudVoice.available) ...[
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.auto_awesome),
          title: Text(selectedCloudVoice?.name ?? 'AI хувийн хоолой сонгох'),
          subtitle: const Text('Тусдаа server API ашиглана'),
          onTap: chooseCloudVoice),
        if (selectedCloudVoice != null) SizedBox(width: double.infinity,
          child: OutlinedButton.icon(onPressed: widget.cloudVoice.busy ? null : generateCloudSpeech,
            icon: const Icon(Icons.auto_awesome), label: const Text('AI хоолойгоор аудио үүсгэх'))),
        const SizedBox(height: 12),
      ],
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: widget.tts.languageAvailable ? () => play(
          titleController.text, textController.text, doc: editingId == null ? null :
          widget.library.documents.where((d) => d.id == editingId).firstOrNull) : null,
        icon: const Icon(Icons.play_arrow), label: const Text('Дуу хоолойгоор уншуулах'))),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: saveDocument,
        icon: const Icon(Icons.save_outlined),
        label: Text(editingId == null ? 'Миний санд хадгалах' : 'Өөрчлөлтийг хадгалах'))),
    ]));
  }

  Future<void> chooseVoice() async {
    if (widget.tts.voices.isEmpty) {
      toast('Энэ хэлний өөр хоолой төхөөрөмж дээр байхгүй байна.'); return;
    }
    await showModalBottomSheet<void>(context: context, showDragHandle: true,
      isScrollControlled: true, builder: (ctx) => SafeArea(child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * .6, child: ListView(children: [
          const Padding(padding: EdgeInsets.all(16), child: SectionHeading('Хоолой сонгох')),
          ListTile(title: const Text('Үндсэн хоолой'), onTap: () async {
            await widget.tts.setVoice(null); if (ctx.mounted) Navigator.pop(ctx);
          }),
          for (final voice in widget.tts.voices)
            ListTile(leading: const Icon(Icons.record_voice_over, color: VFColors.lavender),
              title: Text(voice['name'] ?? 'Voice'), subtitle: Text(voice['locale'] ?? ''),
              trailing: widget.tts.selectedVoice?['name'] == voice['name'] ? const Icon(Icons.check) : null,
              onTap: () async { await widget.tts.setVoice(voice); if (ctx.mounted) Navigator.pop(ctx); }),
        ]))));
  }

  Future<void> chooseCloudVoice() async {
    await widget.cloudVoice.refresh();
    if (widget.cloudVoice.error != null) { toast(widget.cloudVoice.error!); return; }
    if (!mounted) return;
    final selected = await showModalBottomSheet<CloudVoiceProfile>(context: context,
      showDragHandle: true, builder: (sheet) => SafeArea(child: ListView(
        shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.all(16), child: SectionHeading('AI хоолой сонгох')),
          if (widget.cloudVoice.profiles.isEmpty)
            const ListTile(title: Text('AI хоолой алга. Миний хоолой дэлгэцээс үүсгэнэ үү.')),
          for (final profile in widget.cloudVoice.profiles)
            ListTile(leading: const Icon(Icons.mic), title: Text(profile.name),
              onTap: () => Navigator.pop(sheet, profile)),
        ])));
    if (selected != null) setState(() => selectedCloudVoice = selected);
  }

  Future<void> generateCloudSpeech() async {
    final voice = selectedCloudVoice;
    if (voice == null || textController.text.trim().isEmpty) {
      toast('AI хоолой болон текстээ сонгоно уу.'); return;
    }
    final file = await widget.cloudVoice.generate(text: textController.text.trim(), voiceId: voice.id);
    if (!mounted) return;
    if (file == null) { toast(widget.cloudVoice.error ?? 'AI аудио үүссэнгүй.'); return; }
    generatedAudioPath = file.path;
    selectedTitle = titleController.text;
    await widget.tts.stop();
    await cloudPlayer.setFilePath(file.path);
    navigate(8);
    await cloudPlayer.play();
  }

  Widget cloudPlayerPage() => scroll(Column(children: [
    const SizedBox(height: 20), panel(const AudioWave(height: 155)),
    const SizedBox(height: 20),
    Text(selectedTitle, style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8), const Text('AI voice · MP3'),
    const SizedBox(height: 16),
    StreamBuilder<PlayerState>(stream: cloudPlayer.playerStateStream,
      builder: (context, snapshot) => Row(mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(iconSize: 68, color: VFColors.primary,
            onPressed: () async {
              if (cloudPlayer.playing) { await cloudPlayer.pause(); }
              else {
                if (cloudPlayer.processingState == ProcessingState.completed) {
                  await cloudPlayer.seek(Duration.zero);
                }
                await cloudPlayer.play();
              }
            }, icon: Icon(cloudPlayer.playing ? Icons.pause_circle_filled : Icons.play_circle_fill)),
          IconButton(icon: const Icon(Icons.stop), onPressed: cloudPlayer.stop),
        ])),
    const SizedBox(height: 14),
    SizedBox(width: double.infinity, child: FilledButton.icon(
      onPressed: generatedAudioPath == null ? null : () async {
        await Share.shareXFiles([XFile(generatedAudioPath!)], text: selectedTitle);
      }, icon: const Icon(Icons.share), label: const Text('MP3 хуваалцах'))),
  ]));

  Future<void> exportAudio() async {
    if (selectedText.isEmpty) { toast('Уншуулах текст алга.'); return; }
    try {
      await widget.tts.stop();
      final file = await widget.tts.synthesize(selectedText);
      if (!mounted) return;
      await Share.shareXFiles([XFile(file.path)], text: selectedTitle);
    } catch (e) { toast('Аудио гаргах боломжгүй: $e'); }
  }

  int sentenceSeek(int current, {required bool forward}) {
    if (selectedText.isEmpty) return 0;
    final points = <int>[0];
    for (final match in RegExp(r'[.!?…]\s+').allMatches(selectedText)) {
      points.add(match.end);
    }
    points.add(selectedText.length);
    if (forward) {
      return points.firstWhere((p) => p > current + 2, orElse: () => 0);
    }
    final earlier = points.where((p) => p < current - 2).toList();
    return earlier.isEmpty ? 0 : earlier.last;
  }

  Widget playerPage() {
    final current = widget.tts.cursor.clamp(0, selectedText.length);
    final fraction = selectedText.isEmpty ? 0.0 : current / selectedText.length;
    return scroll(Column(children: [
      const SizedBox(height: 12), panel(const Padding(padding: EdgeInsets.all(16),
        child: AudioWave(height: 160))),
      const SizedBox(height: 22),
      Text(selectedTitle.isEmpty ? 'Аудио тоглуулагч' : selectedTitle,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 7),
      Text(widget.tts.language == 'mn-MN' ? 'Монгол · Device TTS' : 'English · Device TTS'),
      const SizedBox(height: 12),
      LinearProgressIndicator(value: fraction),
      const SizedBox(height: 5),
      Text('${(fraction * 100).round()}% · Текстийн явц (аудио хугацаа биш)',
        style: const TextStyle(color: Colors.grey, fontSize: 12)),
      const SizedBox(height: 16),
      panel(ConstrainedBox(constraints: const BoxConstraints(maxHeight: 190),
        child: SingleChildScrollView(child: RichText(text: TextSpan(
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16, height: 1.6),
          children: [
            TextSpan(text: selectedText.substring(0, current), style: const TextStyle(
              color: VFColors.lavender, fontWeight: FontWeight.w600)),
            TextSpan(text: selectedText.substring(current)),
          ]))))),
      const SizedBox(height: 18),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(tooltip: 'Өмнөх өгүүлбэр', iconSize: 34,
          onPressed: () => widget.tts.speak(selectedText,
            from: sentenceSeek(widget.tts.cursor, forward: false)),
          icon: const Icon(Icons.skip_previous_rounded)),
        IconButton(tooltip: 'Stop', iconSize: 34, onPressed: () async {
          await widget.tts.stop(); await saveCursor();
        }, icon: const Icon(Icons.stop_circle_outlined)),
        IconButton(tooltip: widget.tts.speaking ? 'Pause' : 'Play', iconSize: 72,
          color: VFColors.primary, onPressed: () async {
            if (widget.tts.speaking) { await widget.tts.pause(); await saveCursor(); }
            else { final ok = await widget.tts.resume();
              if (!ok) toast(widget.tts.error ?? 'TTS алдаа гарлаа.'); }
          }, icon: Icon(widget.tts.speaking ? Icons.pause_circle_filled : Icons.play_circle_fill)),
        IconButton(tooltip: 'Дараагийн өгүүлбэр', iconSize: 34,
          onPressed: () => widget.tts.speak(selectedText,
            from: sentenceSeek(widget.tts.cursor, forward: true)),
          icon: const Icon(Icons.skip_next_rounded)),
      ]),
      const SizedBox(height: 10),
      Text('Унших хурд: ${widget.tts.speed.toStringAsFixed(1)}x'),
      Slider(value: widget.tts.speed, min: .5, max: 2, divisions: 6, onChanged: widget.tts.setSpeed),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: widget.tts.exporting || !widget.tts.languageAvailable ? null : exportAudio,
        icon: widget.tts.exporting ? const SizedBox(height: 17, width: 17,
          child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined),
        label: const Text('Аудио файл болгон хуваалцах'))),
      const SizedBox(height: 9),
      const Text('Аудио файл үүсгэх боломж нь төхөөрөмжийн TTS engine-ээс хамаарна. '
        'Энэ явцын индикатор нь үсгийн байрлал бөгөөд бодит секунд биш.',
        style: TextStyle(fontSize: 12, color: Colors.grey), textAlign: TextAlign.center),
    ]));
  }

  Widget historyPage() => scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [const Expanded(child: SectionHeading('Сонссон түүх')),
      TextButton.icon(onPressed: widget.history.items.isEmpty ? null : () async {
        final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Түүхийг цэвэрлэх үү?'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Цэвэрлэх'))]));
        if (yes == true) await widget.history.clear();
      }, icon: const Icon(Icons.delete_outline), label: const Text('Цэвэрлэх'))]),
    const SizedBox(height: 10),
    if (widget.history.items.isEmpty) panel(const ListTile(
      title: Text('Сонссон түүх алга.'), subtitle: Text('Текст уншуулсны дараа энд харагдана.'))),
    ...widget.history.items.map((entry) => Padding(padding: const EdgeInsets.only(bottom: 10),
      child: panel(ListTile(leading: const Icon(Icons.headphones, color: VFColors.lavender),
        title: Text(entry.title),
        subtitle: Text('${entry.listenedAt.year}.${entry.listenedAt.month}.${entry.listenedAt.day} '
          '${entry.listenedAt.hour.toString().padLeft(2, '0')}:${entry.listenedAt.minute.toString().padLeft(2, '0')}'),
        trailing: const Icon(Icons.play_arrow), onTap: () => play(entry.title, entry.text))))),
  ]));

  Future<void> openAuth() async {
    await Navigator.push<bool>(context,
      MaterialPageRoute(builder: (ctx) => AuthScreen(auth: widget.auth)));
    if (mounted && widget.auth.user != null) toast('Амжилттай нэвтэрлээ.');
  }

  Widget profilePage() => scroll(Column(children: [
    const SizedBox(height: 8), const CircleAvatar(radius: 40, backgroundColor: VFColors.primary,
      child: Icon(Icons.person, size: 43, color: Colors.white)),
    const SizedBox(height: 12),
    Text(widget.auth.user?.displayName ?? 'Зочин хэрэглэгч',
      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
    const SizedBox(height: 4),
    Text(widget.auth.user?.email ?? 'Local mode · Интернет шаардахгүй'),
    const SizedBox(height: 23),
    panel(Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      stat('${widget.library.documents.length}', 'Материал'),
      stat('${widget.history.items.length}', 'Сонссон'),
      stat('${widget.library.documents.where((d) => d.favorite).length}', 'Дуртай'),
    ])),
    const SizedBox(height: 16),
    panel(Column(children: [
      ListTile(leading: const Icon(Icons.settings_outlined), title: const Text('Тохиргоо'),
        trailing: const Icon(Icons.chevron_right), onTap: () => navigate(7)),
      ListTile(leading: const Icon(Icons.history), title: const Text('Сонссон түүх'),
        trailing: const Icon(Icons.chevron_right), onTap: () => navigate(6)),
      ListTile(leading: const Icon(Icons.cloud_outlined), title: const Text('Cloud хадгалалт'),
        subtitle: Text(widget.auth.configured ? (widget.auth.user == null ? 'Нэвтрээгүй' : 'Firebase идэвхтэй')
          : 'Firebase тохируулаагүй'), onTap: () => navigate(7)),
    ])),
    const SizedBox(height: 18),
    if (widget.auth.user == null) SizedBox(width: double.infinity, child: FilledButton.icon(
      onPressed: openAuth, icon: const Icon(Icons.login), label: const Text('Нэвтрэх / Бүртгүүлэх')))
    else SizedBox(width: double.infinity, child: OutlinedButton.icon(
      onPressed: () async { await widget.auth.signOut(); toast('Гарлаа. Зочин сан руу шилжлээ.'); },
      icon: const Icon(Icons.logout), label: const Text('Гарах'))),
    const SizedBox(height: 16),
    const Text('VoiceFlow AI v1.0 · F.CSM317', style: TextStyle(color: Colors.grey)),
  ]));

  Widget settingsPage() => scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const SectionHeading('Харагдах байдал'),
    panel(Column(children: [
      ListTile(leading: const Icon(Icons.palette_outlined), title: const Text('Theme'),
        trailing: DropdownButton<ThemeMode>(value: widget.mode, underline: const SizedBox(),
          onChanged: (v) { if (v != null) widget.onThemeChanged(v); }, items: const [
            DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
            DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
            DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
          ])),
    ])),
    const SizedBox(height: 18),
    const SectionHeading('Дуу хоолой'),
    panel(Column(children: [
      ListTile(leading: const Icon(Icons.language), title: const Text('TTS хэл'),
        trailing: DropdownButton<String>(value: widget.tts.language,
          underline: const SizedBox(), items: const [
            DropdownMenuItem(value: 'mn-MN', child: Text('Монгол')),
            DropdownMenuItem(value: 'en-US', child: Text('English')),
          ], onChanged: (v) async { if (v != null) await widget.tts.setLanguage(v); })),
      ListTile(title: Text('Унших хурд: ${widget.tts.speed.toStringAsFixed(1)}x')),
      Slider(value: widget.tts.speed, min: .5, max: 2, divisions: 6, onChanged: widget.tts.setSpeed),
    ])),
    const SizedBox(height: 18),
    const SectionHeading('Өгөгдлийн сан'),
    panel(Column(children: [
      ListTile(leading: Icon(widget.auth.configured ? Icons.cloud_done_outlined : Icons.cloud_off_outlined),
        title: const Text('Firebase'), subtitle: Text(widget.auth.configured ?
          (widget.auth.user == null ? 'Нэвтэрсний дараа cloud sync ажиллана.' :
          'Cloud аккаунт: ${widget.auth.user!.email}') :
          'Тохиргоог README файлаас харна уу.')),
      if (widget.library.syncError != null) Padding(padding: const EdgeInsets.all(8),
        child: Text(widget.library.syncError!, style: const TextStyle(color: Colors.orange))),
      ListTile(leading: const Icon(Icons.sync), title: const Text('Cloud-оос синк хийх'),
        trailing: widget.library.syncing ? const CircularProgressIndicator() : const Icon(Icons.chevron_right),
        enabled: widget.auth.user != null && !widget.library.syncing,
        onTap: () async { await widget.library.synchronize();
          if (widget.library.syncError == null) toast('Синк хийгдлээ.'); }),
    ])),
    const SizedBox(height: 18),
    panel(const ListTile(leading: Icon(Icons.info_outline),
      title: Text('Нууцлал ба боломжууд'),
      subtitle: Text('Текст болон дууны бичлэг Local горимд зөвхөн төхөөрөмжид хадгалагдана. '
        'Firebase нэвтрэлттэй үед материал хэрэглэгчийн Firestore санд хадгалагдана. '
        'AI Voice Cloning үйлчилгээ энэ хувилбарт холбогдоогүй. '
        'OCR-ийн Монгол кирилл танилт баталгаагүй.'))),
  ]));
}
