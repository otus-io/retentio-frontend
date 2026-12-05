import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/fact_quality.dart';

void main() {
  group('FactQuality.fromJson', () {
    test('parses entry indexes and aspects', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human'},
            'audio': {'score': 3, 'model': 'elevenlabs'},
          },
          '2': {
            'text': {'score': '4', 'model': 'claude'},
          },
        },
      });

      expect(quality.entries.keys, containsAll(<int>[0, 2]));
      expect(quality.aspectsAt(0)['text']!.score, 10);
      expect(quality.aspectsAt(0)['text']!.isHuman, isTrue);
      expect(quality.aspectsAt(0)['audio']!.isHuman, isFalse);
      expect(quality.aspectsAt(2)['text']!.score, 4);
      expect(quality.aspectsAt(1), isEmpty);
    });

    test('skips malformed indexes, aspects, scores and models', () {
      final quality = FactQuality.fromJson({
        'entries': {
          'x': {
            'text': {'score': 10, 'model': 'human'},
          },
          '-1': {
            'text': {'score': 10, 'model': 'human'},
          },
          '1': 'not-a-map',
          '2': {
            'text': 'not-a-map',
            'audio': {'score': null, 'model': 'human'},
          },
          '3': {
            'text': {'score': 5, 'model': ''},
          },
          '4': {
            'text': {'score': 2.6, 'model': 'claude'},
          },
        },
      });

      expect(quality.entries.keys, [4]);
      expect(quality.aspectsAt(4)['text']!.score, 2);
    });

    test('tolerates a missing or non-map entries key', () {
      expect(FactQuality.fromJson({}).entries, isEmpty);
      expect(FactQuality.fromJson({'entries': 7}).entries, isEmpty);
    });

    test('aspect toJson keeps score and model', () {
      const aspect = FactQualityAspect(score: 10, model: 'human');
      expect(aspect.toJson(), {'score': 10, 'model': 'human'});
    });

    test('reads and echoes the signer of a human aspect', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human', 'by': 'alice'},
            'audio': {'score': 10, 'model': 'human', 'by': ''},
          },
        },
      });
      final text = quality.aspectsAt(0)['text']!;
      expect(text.by, 'alice');
      expect(text.toJson(), {'score': 10, 'model': 'human', 'by': 'alice'});
      expect(quality.aspectsAt(0)['audio']!.by, isNull);
    });
  });

  group('FactQualityStats.fromJson', () {
    test('reads counters and defaults missing ones to zero', () {
      final stats = FactQualityStats.fromJson({
        'verified_aspects': 12,
        'total_aspects': '40',
        'total_facts': 25,
        'edited_count': '3',
      });
      expect(stats.verifiedAspects, 12);
      expect(stats.totalAspects, 40);
      expect(stats.totalFacts, 25);
      expect(stats.editedCount, 3);

      final empty = FactQualityStats.fromJson({'verified_aspects': <int>[]});
      expect(empty.verifiedAspects, 0);
      expect(empty.totalAspects, 0);
      expect(empty.totalFacts, 0);
      expect(empty.editedCount, 0);
    });

    test('reads per-column counters', () {
      final stats = FactQualityStats.fromJson({
        'columns': {
          '0': {'verified_aspects': 1, 'total_aspects': 4},
          '1': {'verified_aspects': 0, 'total_aspects': 2},
        },
      });

      expect(stats.columnAt(0)?.completionPercent, 25);
      expect(stats.columnAt(1)?.completionPercent, 0);
      expect(stats.columnAt(2), isNull);
    });
  });

  group('FactQualityColumnStats', () {
    test('is complete only when every aspect is verified', () {
      const done = FactQualityColumnStats(verifiedAspects: 4, totalAspects: 4);
      expect(done.isComplete, isTrue);
      expect(done.completionPercent, 100);
      const empty = FactQualityColumnStats(verifiedAspects: 0, totalAspects: 0);
      expect(empty.isComplete, isFalse);
    });

    test('never rounds up to 100 before complete', () {
      const almost = FactQualityColumnStats(
        verifiedAspects: 199,
        totalAspects: 200,
      );
      expect(almost.isComplete, isFalse);
      expect(almost.completionPercent, 99);
    });

    test('rounds completion percent', () {
      const stats = FactQualityColumnStats(verifiedAspects: 1, totalAspects: 3);
      expect(stats.completionPercent, 33);
      expect(
        const FactQualityColumnStats(
          verifiedAspects: 0,
          totalAspects: 0,
        ).completionPercent,
        0,
      );
    });
  });

  group('qaScoreableAspects', () {
    test('lists only aspects the entry actually has', () {
      expect(qaScoreableAspects(const FactEntry(text: 'hi')), ['text']);
      expect(qaScoreableAspects(const FactEntry(audio: 'aud1')), ['audio']);
      expect(qaScoreableAspects(const FactEntry(text: ' hi ', audio: 'aud1')), [
        'text',
        'audio',
      ]);
      expect(qaScoreableAspects(const FactEntry(image: 'img1')), isEmpty);
    });
  });

  group('qaHumanVerifiedIndexes', () {
    const human = FactQualityAspect(score: 10, model: 'human');
    const ai = FactQualityAspect(score: 10, model: 'claude');
    const entries = [
      FactEntry(text: 'a', audio: 'aud-a'),
      FactEntry(text: 'b', audio: 'aud-b'),
      FactEntry(text: 'c'),
      FactEntry(image: 'img'),
      FactEntry(text: 'e'),
    ];

    test('lists active columns with every scoreable aspect human', () {
      const quality = FactQuality(
        entries: {
          0: {'text': human, 'audio': human},
          1: {'text': human, 'audio': ai},
          2: {'text': human},
          4: {'text': human},
        },
      );
      expect(
        qaHumanVerifiedIndexes(
          quality: quality,
          entries: entries,
          activeColumnIndexes: const {0, 1, 2, 3},
        ),
        {0, 2},
      );
    });

    test('skips a human score below 10, which does not count', () {
      const quality = FactQuality(
        entries: {
          2: {'text': FactQualityAspect(score: 1, model: 'human')},
        },
      );
      expect(
        qaHumanVerifiedIndexes(
          quality: quality,
          entries: entries,
          activeColumnIndexes: const {2},
        ),
        isEmpty,
      );
    });

    test('is empty without a quality record', () {
      expect(
        qaHumanVerifiedIndexes(
          entries: entries,
          activeColumnIndexes: const {0, 1, 2, 3, 4},
        ),
        isEmpty,
      );
    });
  });

  group('qaMergedQualityEntries', () {
    const entries = [
      FactEntry(text: 'a', audio: 'aud-a'),
      FactEntry(text: 'b'),
      FactEntry(image: 'img'),
    ];

    test('scores checked columns as human/10 on every scoreable aspect', () {
      final merged = qaMergedQualityEntries(
        entries: entries,
        checkedIndexes: {0},
      );

      expect(merged, {
        '0': {
          'text': {'score': 10, 'model': 'human'},
          'audio': {'score': 10, 'model': 'human'},
        },
      });
    });

    test('keeps the signer\'s human score below 10 on unchecked columns', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '1': {
            'text': {'score': 1, 'model': 'human', 'by': 'bob'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: {0},
        signer: 'bob',
      );

      expect(merged['1'], {
        'text': {'score': 1, 'model': 'human', 'by': 'bob'},
      });
    });

    test('keeps prior AI scores on unchecked columns', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '1': {
            'text': {'score': 2, 'model': 'claude'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: const {},
      );

      expect(merged, {
        '1': {
          'text': {'score': 2, 'model': 'claude'},
        },
      });
    });

    test('drops human scores from unchecked columns', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human'},
            'audio': {'score': 5, 'model': 'elevenlabs'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: const {},
      );

      expect(merged, {
        '0': {
          'audio': {'score': 5, 'model': 'elevenlabs'},
        },
      });
    });

    test('human sign-off overrides a prior AI score on the same aspect', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '1': {
            'text': {'score': 2, 'model': 'claude'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: {1},
      );

      expect(merged, {
        '1': {
          'text': {'score': 10, 'model': 'human'},
        },
      });
    });

    test('omits columns with nothing to score', () {
      final merged = qaMergedQualityEntries(
        entries: entries,
        checkedIndexes: {2},
      );

      expect(merged, isEmpty);
    });

    test('preserves quality on inactive columns', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human'},
          },
          '1': {
            'text': {'score': 2, 'model': 'claude'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: const {},
        activeColumnIndexes: {0},
      );

      expect(merged, {
        '1': {
          'text': {'score': 2, 'model': 'claude'},
        },
      });
    });

    test('echoes the signer of preserved sign-offs; new ones omit it', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '1': {
            'text': {'score': 10, 'model': 'human', 'by': 'author'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: const {0},
        activeColumnIndexes: {0},
      );

      expect(merged['0'], {
        'text': {'score': 10, 'model': 'human'},
        'audio': {'score': 10, 'model': 'human'},
      });
      expect(merged['1'], {
        'text': {'score': 10, 'model': 'human', 'by': 'author'},
      });
    });

    test('a checked column re-signs; the server decides who keeps it', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human', 'by': 'alice'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: const {0},
        signer: 'bob',
      );

      expect(merged['0'], {
        'text': {'score': 10, 'model': 'human'},
        'audio': {'score': 10, 'model': 'human'},
      });
    });

    test('unchecking withdraws only the signer\'s own sign-offs', () {
      final quality = FactQuality.fromJson({
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human', 'by': 'alice'},
            'audio': {'score': 10, 'model': 'human', 'by': 'bob'},
          },
        },
      });

      final merged = qaMergedQualityEntries(
        quality: quality,
        entries: entries,
        checkedIndexes: const {},
        signer: 'bob',
      );

      expect(merged, {
        '0': {
          'text': {'score': 10, 'model': 'human', 'by': 'alice'},
        },
      });
    });
  });
}
