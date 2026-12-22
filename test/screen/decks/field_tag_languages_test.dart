import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/screen/decks/widgets/field_tag_languages.dart';

void main() {
  test('holds the 29 listed languages with unique, valid tags', () {
    final tags = kFieldTagLanguages.map((l) => l.tag).toSet();
    // Mandarin counts once but has a tag per script.
    expect(kFieldTagLanguages.length, 30);
    expect(tags.length, 30);
    for (final tag in tags) {
      expect(tag, matches(r'^[a-z0-9]([a-z0-9-]{0,30}[a-z0-9])?$'));
    }
  });

  test('labels each language in the app language plus its own', () {
    final ja = kFieldTagLanguages.firstWhere((l) => l.tag == 'ja');
    expect(ja.label('en'), 'Japanese · 日本語');
    expect(ja.label('zh'), '日语 · 日本語');
    expect(ja.label('ja'), '日本語');
  });
}
