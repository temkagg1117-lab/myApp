import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/document.dart';
import 'local_database.dart';

/// Local-first documents with per-account cache and optional user-scoped Firestore.
/// Guest documents are intentionally NOT uploaded on sign-in.
class LibraryService extends ChangeNotifier {
  final List<VoiceDocument> _documents = [];
  final LocalDatabase _database = LocalDatabase();
  List<VoiceDocument> get documents => List.unmodifiable(_documents);
  String? _userId;
  bool _cloudEnabled = false;
  bool syncing = false;
  String? syncError;

  String get _scope => _userId ?? 'guest';
  String get _legacyKey => _userId == null ? 'voiceflow_documents_v1' : 'voiceflow_documents_user_$_userId';
  String? get currentUserId => _userId;

  CollectionReference<Map<String, dynamic>>? get _remote =>
      (_cloudEnabled && _userId != null) ? FirebaseFirestore.instance
          .collection('users').doc(_userId).collection('documents') : null;

  Future<void> load() async {
    // One-time automatic migration from VoiceFlow v0.2 SharedPreferences.
    final prefs = await SharedPreferences.getInstance();
    final migrationKey = 'voiceflow_sqlite_migrated_${_scope}';
    if (!(prefs.getBool(migrationKey) ?? false)) {
      try {
        final raw = prefs.getString(_legacyKey);
        if (raw != null) {
          final values = jsonDecode(raw) as List<dynamic>;
          for (final value in values) {
            final doc = VoiceDocument.fromJson(Map<String, dynamic>.from(value as Map));
            await _database.upsert(_scope, doc);
          }
        }
        await prefs.setBool(migrationKey, true);
      } catch (e) { debugPrint('SQLite migration failed: $e'); }
    }
    _documents..clear()..addAll(await _database.read(_scope));
    _sort();
    notifyListeners();
  }

  Future<void> bindAccount(String? uid, {required bool cloudEnabled}) async {
    if (_userId == uid && _cloudEnabled == cloudEnabled) return;
    _userId = uid;
    _cloudEnabled = cloudEnabled;
    syncError = null;
    await load();
    if (uid != null && cloudEnabled) await synchronize();
  }

  Future<void> synchronize() async {
    final remote = _remote;
    if (remote == null || syncing) return;
    final expectedScope = _scope;
    syncing = true; syncError = null; notifyListeners();
    try {
      final snapshot = await remote.get();
      if (_scope != expectedScope) return;
      final cloudDocs = snapshot.docs.map((d) => VoiceDocument.fromJson(d.data())).toList();
      final byId = <String, VoiceDocument>{for (final doc in _documents) doc.id: doc};
      for (final doc in cloudDocs) {
        final existing = byId[doc.id];
        if (existing == null || doc.updatedAt.isAfter(existing.updatedAt)) {
          byId[doc.id] = doc;
        }
      }
      // Push any locally newer document to the signed-in user's namespace.
      final cloudMap = {for (final d in cloudDocs) d.id: d};
      for (final item in byId.values) {
        final remoteVersion = cloudMap[item.id];
        if (remoteVersion == null || item.updatedAt.isAfter(remoteVersion.updatedAt)) {
          await remote.doc(item.id).set(item.toJson());
        }
      }
      if (_scope != expectedScope) return;
      _documents..clear()..addAll(byId.values);
      await _persist();
    } catch (e) {
      syncError = 'Cloud sync амжилтгүй. Өгөгдөл төхөөрөмж дээр хадгалагдсан. $e';
      debugPrint(syncError);
    } finally { syncing = false; notifyListeners(); }
  }

  void _sort() => _documents.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  Future<void> _persist() async {
    _sort();
    await _database.replaceAll(_scope, _documents);
    notifyListeners();
  }

  Future<void> _upsert(VoiceDocument item) async {
    final i = _documents.indexWhere((doc) => doc.id == item.id);
    if (i < 0) { _documents.insert(0, item); } else { _documents[i] = item; }
    await _persist();
    try { await _remote?.doc(item.id).set(item.toJson()); }
    catch (e) { syncError = 'Cloud хадгалалт амжилтгүй: $e'; notifyListeners(); }
  }

  Future<VoiceDocument> add(String title, String text,
      {String source = 'text', String category = 'Ерөнхий'}) async {
    final now = DateTime.now();
    final item = VoiceDocument(
      id: now.microsecondsSinceEpoch.toString(),
      title: title.trim().isEmpty ? 'Нэргүй бичвэр' : title.trim(),
      text: text.trim(), createdAt: now, source: source, category: category,
    );
    await _upsert(item);
    return item;
  }

  Future<void> update(String id, String title, String text,
      {String? category, String? source}) async {
    final i = _documents.indexWhere((d) => d.id == id);
    if (i < 0) return;
    await _upsert(_documents[i].copyWith(
      title: title.trim().isEmpty ? 'Нэргүй бичвэр' : title.trim(),
      text: text.trim(), category: category, source: source));
  }

  Future<void> updatePosition(String id, int charIndex) async {
    final i = _documents.indexWhere((d) => d.id == id);
    if (i >= 0) await _upsert(_documents[i].copyWith(lastPosition: charIndex));
  }

  Future<void> toggleFavorite(String id) async {
    final i = _documents.indexWhere((d) => d.id == id);
    if (i >= 0) await _upsert(_documents[i].copyWith(favorite: !_documents[i].favorite));
  }

  Future<void> delete(String id) async {
    _documents.removeWhere((d) => d.id == id);
    await _persist();
    try { await _remote?.doc(id).delete(); }
    catch (e) { syncError = 'Cloud устгал амжилтгүй: $e'; notifyListeners(); }
  }
}
