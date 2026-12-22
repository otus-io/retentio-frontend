import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/models/shared_suggestion.dart';

void main() {
  group('SharedSuggestion', () {
    test('parses an audio suggestion', () {
      final s = SharedSuggestion.fromJson({
        'fact_id': 'f1',
        'label': 'Word',
        'aspect': 'audio',
        'kind': 'replace',
        'preview': 'hola',
        'signer': 'ada',
        'source_deck_name': 'Spanish',
        'before': {'audio': true},
        'after': {'audio': true},
      });
      expect(s.key, 'f1:Word:audio');
      expect(s.isCorrection, isFalse);
      expect(s.before.audio, isTrue);
      expect(s.after.text, '');
      expect(s.translation, isEmpty);
      expect(s.scope, {
        'scope': 'entry',
        'fact_id': 'f1',
        'label': 'Word',
        'aspect': 'audio',
      });
    });

    test('parses a correction with the columns it unsigns', () {
      final s = SharedSuggestion.fromJson({
        'fact_id': 'f3',
        'label': 'Sentence',
        'aspect': 'text',
        'kind': 'correct',
        'before': {'audio': false, 'text': 'helo'},
        'after': {'text': 'hello'},
        'translation': ['Meaning', 7],
      });
      expect(s.isCorrection, isTrue);
      expect(s.before.text, 'helo');
      expect(s.after.text, 'hello');
      expect(s.translation, ['Meaning', '7']);
    });

    test('tolerates missing and mistyped fields', () {
      final s = SharedSuggestion.fromJson({'before': 'x', 'translation': 1});
      expect(s.factId, '');
      expect(s.kind, '');
      expect(s.before.audio, isFalse);
      expect(s.translation, isEmpty);
    });
  });

  group('SharedSuggestionPage', () {
    test('parses summary, items and cursor', () {
      final page = SharedSuggestionPage.fromJson({
        'summary': {'open': 3, 'accepted': 1, 'dismissed': 2, 'withdrawn': 4},
        'items': [
          {'fact_id': 'f1'},
          'junk',
        ],
        'next_cursor': 'f1:Word:audio',
      });
      expect(page.summary.open, 3);
      expect(page.summary.accepted, 1);
      expect(page.summary.dismissed, 2);
      expect(page.summary.withdrawn, 4);
      expect(page.items.map((i) => i.factId), ['f1']);
      expect(page.hasMore, isTrue);
    });

    test('an empty body is an empty last page', () {
      final page = SharedSuggestionPage.fromJson({'summary': 'x', 'items': 1});
      expect(page.items, isEmpty);
      expect(page.summary.open, 0);
      expect(page.hasMore, isFalse);
    });
  });

  group('SharedAcceptResult', () {
    test('counts each outcome list', () {
      final r = SharedAcceptResult.fromJson({
        'accepted': [{}, {}],
        'refreshed': [{}],
        'withdrawn': 'x',
      });
      expect(r.accepted, 2);
      expect(r.refreshed, 1);
      expect(r.withdrawn, 0);
      expect(r.failed, 0);
    });
  });
}
