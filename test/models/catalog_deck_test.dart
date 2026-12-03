import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/models/catalog_deck.dart';

void main() {
  Map<String, dynamic> row({Object? qaVerified}) => {
    'id': 'src-1',
    'name': 'N5',
    'owner': 'alice',
    'fields': ['A', 'B'],
    'published_version': 2,
    'fact_count': 10,
    'qa_verified': ?qaVerified,
  };

  test('counts cards, falling back to facts from older servers', () {
    final deck = CatalogDeck.fromJson({...row(), 'card_count': 20});
    expect(deck.cardTotal, 20);
    expect(deck.toJson()['card_count'], 20);

    expect(CatalogDeck.fromJson(row()).cardTotal, 10);
  });

  test('reads contributors and defaults them to none', () {
    final credited = CatalogDeck.fromJson({
      ...row(),
      'contributors': ['bob', 'carol'],
      'contributor_count': 12,
    });
    expect(credited.contributors, ['bob', 'carol']);
    expect(credited.contributorCount, 12);
    expect(credited.toJson()['contributor_count'], 12);

    final none = CatalogDeck.fromJson(row());
    expect(none.contributors, isEmpty);
    expect(none.contributorCount, 0);
  });

  test('reads contributor_counts, keeping only positive numbers', () {
    final deck = CatalogDeck.fromJson({
      ...row(),
      'contributor_counts': {
        'carol': {'total': 3, 'new_clips': 2.0, 'text_edits': 0, 'other': 'x'},
        'bob': 'not a map',
      },
    });
    expect(deck.contributorCounts, {
      'carol': {'total': 3, 'new_clips': 2},
    });

    expect(CatalogDeck.fromJson(row()).contributorCounts, isEmpty);
    expect(
      CatalogDeck.fromJson({
        ...row(),
        'contributor_counts': [],
      }).contributorCounts,
      isEmpty,
    );
  });

  test('reads import_count and defaults it to zero', () {
    final imported = CatalogDeck.fromJson({...row(), 'import_count': 42});
    expect(imported.importCount, 42);
    expect(imported.toJson()['import_count'], 42);
    expect(CatalogDeck.fromJson(row()).importCount, 0);
  });

  test('reads qa_verified and defaults it to false', () {
    expect(CatalogDeck.fromJson(row(qaVerified: true)).qaVerified, isTrue);
    expect(CatalogDeck.fromJson(row()).qaVerified, isFalse);
    for (final loose in <Object>['true', 1, 'yes']) {
      expect(CatalogDeck.fromJson(row(qaVerified: loose)).qaVerified, isFalse);
    }
    expect(
      CatalogDeck.fromJson(row(qaVerified: true)).toJson()['qa_verified'],
      isTrue,
    );
  });

  test('names people by display name, or @username without one', () {
    final named = CatalogDeck.fromJson({
      ...row(),
      'owner_display_name': 'Alice T.',
      'contributors': ['bob', 'carol'],
      'contributor_display_names': {'bob': 'Bobby'},
    });
    expect(named.ownerName, 'Alice T.');
    expect(named.ownerLabel, 'Alice T.');
    expect(named.contributorLabel('bob'), 'Bobby');
    expect(named.contributorLabel('carol'), '@carol');

    final plain = CatalogDeck.fromJson({...row(), 'owner_display_name': ''});
    expect(plain.ownerName, 'alice');
    expect(plain.ownerLabel, '@alice');
    expect(CatalogDeck.fromJson(row()).ownerLabel, '@alice');
    expect(CatalogDeck.fromJson(row()).contributorDisplayNames, isEmpty);
  });
}
