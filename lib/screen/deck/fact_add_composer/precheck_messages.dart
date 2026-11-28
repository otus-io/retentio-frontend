import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/services/apis/media_service.dart';

class AddFactPrecheckMessages {
  AddFactPrecheckMessages._();

  static String message(
    AppLocalizations loc,
    MediaPrecheck pre,
    MediaSlotKind slot,
  ) {
    switch (pre) {
      case MediaPrecheck.ok:
        return '';
      case MediaPrecheck.fileTooLarge:
        return loc.addFactFileTooLarge(
          MediaService.maxBytesFor(slot) ~/ (1024 * 1024),
        );
      case MediaPrecheck.unknownType:
        return loc.addFactFileTypeNotSupported;
      case MediaPrecheck.wrongType:
        return loc.addFactFileWrongSlot;
      case MediaPrecheck.fileNotFound:
        return loc.addFactUploadFailed;
    }
  }
}
