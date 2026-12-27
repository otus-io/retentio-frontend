import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/utils/natural_sort.dart';

void main() {
  void expectOrder(String name, List<String> expected) {
    test(name, () {
      expect(sortedNaturally(expected.reversed, (s) => s), expected);
    });
  }

  expectOrder('numbers inside text sort by value', [
    'abc 1 d',
    'abc 2 d',
    'abc 10 d',
  ]);
  expectOrder('every number counts, in reading order', [
    'Unit 1-2',
    'Unit 1-10',
    'Unit 2-1',
  ]);
  expectOrder('case and separators around numbers are ignored', [
    'lesson1',
    'Lesson 2',
    'LESSON-3',
    'lesson_10',
    'Lesson  11',
  ]);
  expectOrder('Japanese text and full-width forms', ['第1課', '第２課', '第10課']);
  expectOrder('full-width letters match plain ones', ['L2', 'Ｌ１０', 'L11']);
  expectOrder('leading zeros do not change the value', ['L02', 'L3', 'L010']);
  expectOrder('numbers too large for an int still compare', [
    'id 99999999999999999998',
    'id 99999999999999999999',
    'id 100000000000000000000',
  ]);
  expectOrder('numbers first, then a shorter name before its extension', [
    '2 kanji',
    'kanji',
    'kanji 1',
    'kanji 1 extra',
    'verbs',
  ]);
  expectOrder('names equal by these rules keep a fixed order', ['A 1', 'a 1']);

  test('sorts any item by its text and leaves the input alone', () {
    final input = [(id: 'x', name: 'L10'), (id: 'y', name: 'L9')];
    final sorted = sortedNaturally(input, (tag) => tag.name);
    expect(sorted.map((tag) => tag.id), ['y', 'x']);
    expect(input.first.id, 'x');
  });
}
