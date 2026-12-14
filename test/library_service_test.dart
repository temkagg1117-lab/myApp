import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as path;
import 'package:voiceflow_ai/services/library_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await deleteDatabase(path.join(await getDatabasesPath(), 'voiceflow_ai.db'));
  });

  test('SQLite CRUD and account namespaces', () async {
    final library = LibraryService();
    await library.load();
    final doc = await library.add('Лекц', 'Сайн байна уу', category: 'Сургалт');
    expect(library.documents.length, 1);
    await library.toggleFavorite(doc.id);
    expect(library.documents.single.favorite, true);
    await library.update(doc.id, 'Лекц 2', 'Шинэ текст');
    expect(library.documents.single.title, 'Лекц 2');
    await library.bindAccount('user-A', cloudEnabled: false);
    expect(library.documents, isEmpty);
    await library.bindAccount(null, cloudEnabled: false);
    expect(library.documents.single.title, 'Лекц 2');
    await library.delete(doc.id);
    expect(library.documents, isEmpty);
  });
}
