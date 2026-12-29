import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_scheduler.dart';

// The same cases as backend `api/tests/unit/study_more_test.go`, so that a
// downloaded deck and the server pick the same cards.
const _hour = 3600;
const _day = 24 * _hour;
const _now = 1800000000;

OfflineCard _card(String id, int last, int due) => OfflineCard(
  deckId: 'd1',
  id: id,
  factId: 'f-$id',
  template: const [
    [0],
    [1],
  ],
  lastReview: last,
  dueDate: due,
);

OfflineCard _seen(String id, int ago, int interval) =>
    _card(id, _now - ago, _now - ago + interval);
OfflineCard _unseen(String id, int due) => _card(id, due - 1, due);
OfflineCard _hidden(OfflineCard card) => card.copyWith(hidden: true);
final _corrupt = _card('bad', _now - _day, _now - _day);

/// Every card a mode serves, taking the first one away each time.
List<String> _order(List<OfflineCard> cards, StudyMode mode) {
  final left = [...cards];
  final ids = <String>[];
  String? expected;
  while (true) {
    final s = selectNextCards(left, nowSec: _now, mode: mode);
    if (expected != null) expect(s.card?.id, expected);
    if (s.isEmpty) return ids;
    expected = s.nextCard?.id;
    ids.add(s.card!.id);
    left.removeWhere((c) => c.id == s.card!.id);
  }
}

void main() {
  group('selection', () {
    final cards = [
      _seen('due-late', 3 * _day, _day),
      _seen('due-now', 2 * _day, 2 * _day),
      _unseen('new-due', _now - 10),
      _unseen('new-due-now', _now),
      _seen('ahead-100d', 95 * _day, 100 * _day),
      _seen('ahead-10d', 8 * _day, 10 * _day),
      _seen('ahead-1d', 13 * _hour, _day),
      _seen('recent', _hour, 2 * _hour),
      _unseen('new-far', _now + 400 * _day),
      _unseen('new-next', _now + 1),
      _hidden(_seen('h-due', 9 * _day, 60)),
      _hidden(_unseen('h-new', _now + _day)),
      _hidden(_seen('h-ahead', _day, 9 * _day)),
      _corrupt,
    ];
    const due = ['new-due', 'due-late', 'due-now', 'new-due-now'];
    const ahead = ['ahead-100d', 'ahead-10d', 'ahead-1d'];
    for (final (mode, ids) in [
      (StudyMode.due, due),
      (StudyMode.ahead, [...due, ...ahead]),
      (StudyMode.again, [...due, ...ahead, 'recent']),
      (StudyMode.unseen, ['new-next', 'new-far']),
    ]) {
      test('${mode.name} serves its cards in order', () {
        final random = Random(1);
        for (var i = 0; i < 20; i++) {
          expect(_order([...cards]..shuffle(random), mode), ids);
        }
        expect(_order([_corrupt, _hidden(_seen('y', 9, 5))], mode), isEmpty);
      });
    }

    test('ties go to the smaller id', () {
      for (final (mode, make) in [
        (StudyMode.due, (String id) => _seen(id, 2 * _day, _day)),
        (StudyMode.ahead, (String id) => _seen(id, _day, 2 * _day)),
        (StudyMode.again, (String id) => _seen(id, 60, _day)),
        (StudyMode.unseen, (String id) => _unseen(id, _now + 60)),
      ]) {
        expect(_order(['b', 'c', 'a'].map(make).toList(), mode), [
          'a',
          'b',
          'c',
        ]);
      }
    });

    test('ahead needs a last review at least 12 hours ago', () {
      expect(
        _order([
          _seen('at', 12 * _hour, 10 * _day),
          _seen('under', 12 * _hour - 1, 10 * _day),
        ], StudyMode.ahead),
        ['at'],
      );
    });

    test('a due card comes before one whose urgency rounds up to 1', () {
      expect(
        _order([
          _seen('a-almost', 1000 * _day - 1, 1000 * _day),
          _seen('b-due', _day, _day),
        ], StudyMode.ahead),
        ['b-due', 'a-almost'],
      );
    });

    test('again serves the most urgent card first', () {
      const minute = 60;
      final a = _seen('a-easy', 10 * minute, 20 * minute);
      final b = _seen('b-hard', 6 * minute, 8 * minute);
      final c = _seen('c-easy', 3 * minute, 20 * minute);
      expect(_order([a, b, c], StudyMode.again), [
        'b-hard',
        'a-easy',
        'c-easy',
      ]);
      final reviewed = _seen('b-hard', 0, 5 * minute);
      expect(_order([a, reviewed, c], StudyMode.again), [
        'a-easy',
        'c-easy',
        'b-hard',
      ]);
      expect(_order([reviewed], StudyMode.again), ['b-hard']);
    });
  });

  group('buildStudyMore', () {
    final scope = [
      _unseen('u1', _now + 3 * _day),
      _unseen('u2', _now + 4 * _day),
      _seen('ahead', 2 * _day, 9 * _day),
      _seen('recent', 120, 600),
      _hidden(_seen('h', 60, 61)),
      _hidden(_unseen('hu', _now + 1)),
      _corrupt,
    ];

    test('counts the scope and the rest of the deck', () {
      StudyMore more({required int deckDue, required int deckUnseen}) =>
          StudyMore(
            unseen: 2,
            ahead: 1,
            seen: 2,
            deckDue: deckDue,
            deckUnseen: deckUnseen,
            nextDueIn: 480,
          );
      expect(
        buildStudyMore(scope, scope, nowSec: _now),
        more(deckDue: 0, deckUnseen: 2),
      );
      expect(
        buildStudyMore(scope, [
          _seen('d1', _day, 60),
          _unseen('d2', _now),
          _unseen('u3', _now + 1),
          _seen('other-ahead', 2 * _day, 9 * _day),
          _hidden(_seen('hd', _day, 60)),
          ...scope,
        ], nowSec: _now),
        more(deckDue: 2, deckUnseen: 3),
      );
    });

    test('is null without a card to study', () {
      final rest = [_seen('d', _day, 60)];
      for (final empty in [
        <OfflineCard>[],
        [_hidden(_seen('h', 60, 90))],
        [_corrupt],
      ]) {
        expect(buildStudyMore(empty, rest, nowSec: _now), isNull);
      }
    });

    test('counts the cards the modes serve', () {
      final random = Random(1);
      for (var round = 0; round < 100; round++) {
        final cards = [
          for (var i = 0; i < 12; i++)
            (random.nextBool()
                    ? _unseen('$i', _now + 1 + random.nextInt(_day))
                    : _seen(
                        '$i',
                        random.nextInt(2 * _day),
                        2 * _day + random.nextInt(_day),
                      ))
                .copyWith(hidden: random.nextInt(5) == 0),
        ];
        final more = buildStudyMore(cards, cards, nowSec: _now)!;
        expect(_order(cards, StudyMode.due), isEmpty);
        expect(_order(cards, StudyMode.unseen), hasLength(more.unseen));
        expect(_order(cards, StudyMode.ahead), hasLength(more.ahead));
        expect(_order(cards, StudyMode.again), hasLength(more.seen));
      }
    });
  });
}
