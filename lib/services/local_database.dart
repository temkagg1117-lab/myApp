import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/document.dart';

/// Fully local SQLite repository; Android needs no Firebase account or network.
class LocalDatabase {
  Database? _handle;

  Future<Database> get database async {
    if (_handle != null) return _handle!;
    final folder = await getDatabasesPath();
    final path = p.join(folder, 'voiceflow_ai.db');
    _handle = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE documents (
          user_scope TEXT NOT NULL,
          id TEXT NOT NULL,
          title TEXT NOT NULL,
          body TEXT NOT NULL,
          source TEXT NOT NULL,
          category TEXT NOT NULL,
          favorite INTEGER NOT NULL DEFAULT 0,
          last_position INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          PRIMARY KEY (user_scope, id)
        )
      ''');
      await db.execute('CREATE INDEX idx_documents_scope_updated '
          'ON documents(user_scope, updated_at DESC)');
    });
    return _handle!;
  }

  Map<String, Object?> _toRow(String scope, VoiceDocument d) => {
    'user_scope': scope,
    'id': d.id,
    'title': d.title,
    'body': d.text,
    'source': d.source,
    'category': d.category,
    'favorite': d.favorite ? 1 : 0,
    'last_position': d.lastPosition,
    'created_at': d.createdAt.toIso8601String(),
    'updated_at': d.updatedAt.toIso8601String(),
  };

  VoiceDocument _fromRow(Map<String, Object?> row) => VoiceDocument(
    id: row['id'] as String,
    title: row['title'] as String,
    text: row['body'] as String,
    source: row['source'] as String,
    category: row['category'] as String,
    favorite: row['favorite'] == 1,
    lastPosition: (row['last_position'] as num).toInt(),
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  Future<List<VoiceDocument>> read(String scope) async {
    final db = await database;
    final rows = await db.query('documents', where: 'user_scope = ?',
      whereArgs: [scope], orderBy: 'updated_at DESC');
    return rows.map(_fromRow).toList();
  }

  Future<void> upsert(String scope, VoiceDocument doc) async {
    final db = await database;
    await db.insert('documents', _toRow(scope, doc),
      conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String scope, String docId) async {
    final db = await database;
    await db.delete('documents', where: 'user_scope = ? AND id = ?',
      whereArgs: [scope, docId]);
  }

  Future<void> replaceAll(String scope, List<VoiceDocument> documents) async {
    final db = await database;
    await db.transaction((transaction) async {
      await transaction.delete('documents', where: 'user_scope = ?', whereArgs: [scope]);
      for (final doc in documents) {
        await transaction.insert('documents', _toRow(scope, doc),
          conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
}
