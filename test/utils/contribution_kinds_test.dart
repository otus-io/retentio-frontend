import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/utils/contribution_kinds.dart';

void main() {
  test('labels QA-checked facts after QA reviews', () {
    final en = lookupAppLocalizations(const Locale('en'));

    expect(contributionKindLabel(en, 'qa_facts'), 'Facts QA-checked');
    expect(
      contributionKindOrder.indexOf('qa_facts'),
      contributionKindOrder.indexOf('qa_reviews') + 1,
    );
  });
}
