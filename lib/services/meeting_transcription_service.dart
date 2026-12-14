import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// A transcription is not a verified transcript. Review names, dates and
/// decisions before sharing meeting notes or reading them aloud.
class MeetingTranscript {
  const MeetingTranscript({required this.rawText, required this.cleanText,
    required this.minutesText, this.warning});
  final String rawText;
  final String cleanText;
  final String minutesText;
  final String? warning;
}

/// Sends an explicitly consented recording over USB/adb reverse to a Windows PC.
/// The Python faster-whisper server runs locally; no paid OpenAI API is used.
class MeetingTranscriptionService {
  static const baseUrl = String.fromEnvironment(
    'VOICEFLOW_MEETING_API_BASE_URL', defaultValue: 'http://127.0.0.1:8081');
  static const accessToken = String.fromEnvironment('VOICEFLOW_MEETING_TOKEN');
  static const maxBytes = 24000000;
  static const supportedExtensions = {'mp3', 'mp4', 'mpeg', 'mpga', 'm4a', 'wav', 'webm'};

  Future<MeetingTranscript> transcribe({required String filePath,
      required bool explicitConsent, String language = 'mn'}) async {
    if (!explicitConsent) throw StateError('Бичлэгийг серверт илгээх зөвшөөрөл өгнө үү.');
    final file = File(filePath);
    if (!await file.exists()) throw StateError('Сонгосон аудио файл олдсонгүй.');
    if (!supportedExtensions.contains(p.extension(file.path).replaceFirst('.', '').toLowerCase())) {
      throw StateError('MP3, M4A, MP4, WAV, WEBM файл сонгоно уу.');
    }
    final size = await file.length();
    if (size == 0) throw StateError('Аудио файл хоосон байна.');
    if (size > maxBytes) throw StateError('Бичлэг 24 MB-аас их байна. MP3/M4A болгон шахна уу.');
    final root = Uri.tryParse(baseUrl.trim());
    if (root == null || !root.hasScheme || root.host.isEmpty ||
        (root.scheme != 'https' && !(kDebugMode && root.scheme == 'http'))) {
      throw StateError('Серверийн URL буруу. Production-д HTTPS шаардлагатай.');
    }
    final url = root.resolve('/api/meeting/transcribe');
    final client = http.Client();
    try {
      final request = http.MultipartRequest('POST', url);
      request.fields['consent'] = 'true';
      if (language == 'mn' || language == 'en') request.fields['language'] = language;
      if (accessToken.isNotEmpty) request.headers['X-VoiceFlow-Token'] = accessToken;
      request.files.add(await http.MultipartFile.fromPath('audio', file.path));
      final stream = await client.send(request).timeout(const Duration(minutes: 30));
      final response = await http.Response.fromStream(stream).timeout(const Duration(minutes: 30));
      Map<String, dynamic> data;
      try {
        data = Map<String, dynamic>.from(jsonDecode(utf8.decode(response.bodyBytes)) as Map);
      } on FormatException {
        throw StateError('Сервер JSON хариу буцаасангүй (${response.statusCode}).');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(data['error']?.toString() ?? 'Серверийн алдаа: ${response.statusCode}');
      }
      final raw = data['rawText']?.toString().trim() ?? '';
      if (raw.isEmpty) throw StateError('Бичлэгээс текст танигдсангүй.');
      return MeetingTranscript(
        rawText: raw,
        cleanText: data['cleanText']?.toString().trim() ?? raw,
        minutesText: data['minutesText']?.toString().trim() ?? '',
        warning: data['warning']?.toString(),
      );
    } on TimeoutException {
      throw StateError('Windows локал Whisper удаан ажиллаж байна (30 минутын хязгаар). Богино бичлэг эсвэл base загвар ашиглана уу.');
    } on SocketException {
      throw StateError('Серверт холбогдсонгүй. Windows faster-whisper сервер ажиллаж байгаа эсэх, adb reverse командыг шалгана уу.');
    } on http.ClientException {
      throw StateError('Серверийн холболт тасарлаа. USB болон API хаягаа шалгана уу.');
    } finally {
      client.close();
    }
  }
}
