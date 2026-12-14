import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme.dart';
import 'screens/app_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/auth_service.dart';
import 'services/cloud_voice_service.dart';
import 'services/history_service.dart';
import 'services/import_service.dart';
import 'services/library_service.dart';
import 'services/meeting_transcription_service.dart';
import 'services/recording_service.dart';
import 'services/tts_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = AuthService();
  await auth.initialize();
  final library = LibraryService();
  await library.bindAccount(auth.user?.uid, cloudEnabled: auth.configured);
  final tts = TtsService();
  await tts.initialize();
  final history = HistoryService();
  await history.bindAccount(auth.user?.uid);
  final recorder = RecordingService();
  await recorder.bindAccount(auth.user?.uid);
  final cloudVoice = CloudVoiceService();
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('voiceflow_theme_v2') ?? 'dark';
  final onboardingDone = prefs.getBool('voiceflow_onboarding_v1') ?? false;
  runApp(VoiceFlowApp(
    auth: auth, library: library, tts: tts, history: history,
    recorder: recorder, cloudVoice: cloudVoice, meetingTranscription: MeetingTranscriptionService(),
    imports: ImportService(), firstLaunch: !onboardingDone,
    initialMode: ThemeMode.values.firstWhere((m) => m.name == savedTheme,
      orElse: () => ThemeMode.dark),
  ));
}

class VoiceFlowApp extends StatefulWidget {
  const VoiceFlowApp({super.key, required this.library, required this.tts,
    required this.history, required this.auth, required this.recorder, required this.cloudVoice,
    required this.meetingTranscription,
    required this.imports, required this.initialMode, required this.firstLaunch});
  final LibraryService library;
  final TtsService tts;
  final HistoryService history;
  final AuthService auth;
  final RecordingService recorder;
  final CloudVoiceService cloudVoice;
  final MeetingTranscriptionService meetingTranscription;
  final ImportService imports;
  final ThemeMode initialMode;
  final bool firstLaunch;
  @override State<VoiceFlowApp> createState() => _VoiceFlowAppState();
}

class _VoiceFlowAppState extends State<VoiceFlowApp> {
  late ThemeMode mode;
  late bool showOnboarding;
  String? previousUid;

  @override void initState() {
    super.initState();
    mode = widget.initialMode;
    showOnboarding = widget.firstLaunch;
    previousUid = widget.auth.user?.uid;
    widget.auth.addListener(_authChanged);
  }

  void _authChanged() {
    final uid = widget.auth.user?.uid;
    if (uid != previousUid) {
      previousUid = uid;
      widget.library.bindAccount(uid, cloudEnabled: widget.auth.configured);
      widget.history.bindAccount(uid);
      widget.recorder.bindAccount(uid);
      widget.cloudVoice.reset();
      if (mounted) setState(() {});
    }
  }

  Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('voiceflow_onboarding_v1', true);
    if (mounted) setState(() => showOnboarding = false);
  }

  Future<void> changeTheme(ThemeMode value) async {
    setState(() => mode = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('voiceflow_theme_v2', value.name);
  }

  @override void dispose() {
    widget.auth.removeListener(_authChanged);
    widget.auth.dispose();
    widget.tts.dispose();
    widget.recorder.dispose();
    widget.cloudVoice.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context) => MaterialApp(
    title: 'VoiceFlow AI', debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light), darkTheme: buildTheme(Brightness.dark),
    themeMode: mode,
    home: showOnboarding ? OnboardingScreen(onDone: completeOnboarding) :
      AppShell(library: widget.library, tts: widget.tts,
        history: widget.history, auth: widget.auth, recorder: widget.recorder,
        cloudVoice: widget.cloudVoice, meetingTranscription: widget.meetingTranscription,
        imports: widget.imports, mode: mode, onThemeChanged: changeTheme),
  );
}
