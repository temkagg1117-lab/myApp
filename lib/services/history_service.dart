import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ListeningEntry {
  final String title;
  final String text;
  final DateTime listenedAt;
  const ListeningEntry(this.title, this.text, this.listenedAt);
  Map<String, dynamic> toJson() => {'title': title, 'text': text,
    'listenedAt': listenedAt.toIso8601String()};
  factory ListeningEntry.fromJson(Map<String, dynamic> data) => ListeningEntry(
    data['title']?.toString() ?? 'Материал',
    data['text']?.toString() ?? '',
    DateTime.tryParse(data['listenedAt']?.toString() ?? '') ?? DateTime.now());
}

/// History is stored separately for guest and each signed-in account.
class HistoryService extends ChangeNotifier {
  String? _uid;
  String get _key => _uid == null ? 'voiceflow_history_v2' : 'voiceflow_history_user_$_uid';
  final List<ListeningEntry> _items = [];
  List<ListeningEntry> get items => List.unmodifiable(_items);

  Future<void> bindAccount(String? uid) async {
    _uid = uid;
    await load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _items.clear();
    try {
      final raw = prefs.getString(_key);
      if (raw != null) {
        final items = jsonDecode(raw) as List<dynamic>;
        _items.addAll(items.map((e) => ListeningEntry.fromJson(Map<String, dynamic>.from(e as Map))));
      }
    } catch (e) { debugPrint('History cache error: $e'); }
    notifyListeners();
  }
  Future<void> record(String title, String text) async {
    if (text.trim().isEmpty) return;
    _items.insert(0, ListeningEntry(title, text, DateTime.now()));
    if (_items.length > 100) _items.removeRange(100, _items.length);
    await _save();
  }
  Future<void> clear() async { _items.clear(); await _save(); }
  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_items.map((entry) => entry.toJson()).toList()));
    notifyListeners();
  }
}
