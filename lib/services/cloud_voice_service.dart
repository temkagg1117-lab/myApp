import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class CloudVoiceProfile {
  const CloudVoiceProfile({required this.id, required this.name});
  final String id;
  final String name;
}

/// Optional own-voice cloning using a separately hosted authenticated backend.
/// Example launch: flutter run --dart-define=VOICEFLOW_API_BASE_URL=https://your-api
/// No provider API key is ever embedded in the Flutter client.
class CloudVoiceService extends ChangeNotifier {
  static const baseUrl = String.fromEnvironment('VOICEFLOW_API_BASE_URL');
  bool get endpointConfigured => baseUrl.trim().startsWith('https://') ||
      (kDebugMode && baseUrl.trim().startsWith('http://'));
  bool get available => endpointConfigured && Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;
  bool busy = false;
  String? error;
  List<CloudVoiceProfile> profiles = [];
  void reset() { profiles = []; error = null; notifyListeners(); }

  Future<Map<String, String>> _authHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Эхлээд Firebase аккаунтаараа нэвтэрнэ үү.');
    final token = await user.getIdToken();
    if (token == null) throw StateError('Firebase ID token олдсонгүй.');
    return {'Authorization': 'Bearer $token'};
  }
  Uri _uri(String suffix) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}$suffix');
  void _checkResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode > 299) {
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw StateError(data['error']?.toString() ?? 'API алдаа: ${response.statusCode}');
      } on FormatException {
        throw StateError('Серверийн алдаа: ${response.statusCode}');
      }
    }
  }

  Future<void> refresh() async {
    if (!available) return;
    busy = true; error = null; notifyListeners();
    try {
      final response = await http.get(_uri('/api/voices'), headers: await _authHeaders());
      _checkResponse(response);
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      profiles = (data['voices'] as List<dynamic>).map((item) {
        final v = item as Map<String, dynamic>;
        return CloudVoiceProfile(id: v['id'].toString(), name: v['name'].toString());
      }).toList();
    } catch (e) { error = '$e'; }
    finally { busy = false; notifyListeners(); }
  }

  Future<bool> create({required String filePath, required String name,
    required bool explicitConsent}) async {
    if (!available) { error = 'Voice API болон Firebase нэвтрэлт шаардлагатай.'; notifyListeners(); return false; }
    if (!explicitConsent) { error = 'Зөвшөөрөл шаардлагатай.'; notifyListeners(); return false; }
    busy = true; error = null; notifyListeners();
    try {
      final request = http.MultipartRequest('POST', _uri('/api/voices'));
      request.headers.addAll(await _authHeaders());
      request.fields.addAll({'name': name, 'consent': 'true', 'isOwnVoice': 'true'});
      request.files.add(await http.MultipartFile.fromPath('audio', filePath));
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      _checkResponse(response);
      await refresh();
      return error == null;
    } catch (e) { error = '$e'; return false; }
    finally { busy = false; notifyListeners(); }
  }

  Future<File?> generate({required String text, required String voiceId}) async {
    if (!available) { error = 'Voice API тохируулаагүй.'; notifyListeners(); return null; }
    busy = true; error = null; notifyListeners();
    try {
      final headers = await _authHeaders();
      headers['Content-Type'] = 'application/json';
      final response = await http.post(_uri('/api/tts'), headers: headers,
        body: jsonEncode({'text': text, 'voiceId': voiceId}));
      _checkResponse(response);
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/voiceflow_audio');
      if (!dir.existsSync()) await dir.create(recursive: true);
      final file = File('${dir.path}/ai_voice_${DateTime.now().millisecondsSinceEpoch}.mp3');
      await file.writeAsBytes(response.bodyBytes);
      return file;
    } catch (e) { error = '$e'; return null; }
    finally { busy = false; notifyListeners(); }
  }

  Future<bool> delete(String voiceId) async {
    busy = true; error = null; notifyListeners();
    try {
      final response = await http.delete(_uri('/api/voices/$voiceId'),
        headers: await _authHeaders());
      _checkResponse(response);
      profiles.removeWhere((v) => v.id == voiceId);
      return true;
    } catch (e) { error = '$e'; return false; }
    finally { busy = false; notifyListeners(); }
  }
}
