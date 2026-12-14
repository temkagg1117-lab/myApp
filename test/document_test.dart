import 'package:flutter_test/flutter_test.dart';
import 'package:voiceflow_ai/models/document.dart';

void main() {
  test('VoiceDocument JSON round-trip keeps user fields', () {
    final now = DateTime(2026, 12, 6);
    final doc = VoiceDocument(id: 'abc', title: 'Монгол текст', text: 'Сайн байна уу',
      createdAt: now, source: 'pdf', category: 'Лекц', lastPosition: 4, favorite: true);
    final copy = VoiceDocument.fromJson(doc.toJson());
    expect(copy.id, 'abc');
    expect(copy.title, 'Монгол текст');
    expect(copy.favorite, true);
    expect(copy.source, 'pdf');
    expect(copy.category, 'Лекц');
    expect(copy.lastPosition, 4);
    expect(copy.createdAt, now);
  });

  test('VoiceDocument copyWith preserves identity', () {
    final now = DateTime(2026, 12, 6);
    final doc = VoiceDocument(id: '123', title: 'A', text: 'B', createdAt: now);
    final edited = doc.copyWith(title: 'C', favorite: true);
    expect(edited.id, doc.id);
    expect(edited.text, 'B');
    expect(edited.title, 'C');
    expect(edited.favorite, true);
  });
}
