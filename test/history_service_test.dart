import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voiceflow_ai/services/history_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('History is account-scoped', () async {
    final history = HistoryService();
    await history.bindAccount(null);
    await history.record('Зочин', 'Сайн байна уу');
    await history.bindAccount('user-B');
    expect(history.items, isEmpty);
    await history.bindAccount(null);
    expect(history.items.single.title, 'Зочин');
  });
}
