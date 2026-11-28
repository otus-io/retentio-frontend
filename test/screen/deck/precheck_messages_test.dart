import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/fact_add_composer/precheck_messages.dart';
import 'package:retentio/services/apis/media_service.dart';

void main() {
  final loc = lookupAppLocalizations(const Locale('en'));

  test('file-too-large message shows the enforced limit per slot', () {
    for (final slot in MediaSlotKind.values) {
      final mb = MediaService.maxBytesFor(slot) ~/ (1024 * 1024);
      expect(
        AddFactPrecheckMessages.message(loc, MediaPrecheck.fileTooLarge, slot),
        loc.addFactFileTooLarge(mb),
      );
    }
    expect(
      AddFactPrecheckMessages.message(
        loc,
        MediaPrecheck.fileTooLarge,
        MediaSlotKind.audio,
      ),
      contains('20 MB'),
    );
  });
}
