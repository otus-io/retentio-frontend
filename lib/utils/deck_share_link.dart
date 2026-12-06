import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:share_plus/share_plus.dart';

const String kWebBaseUrl = 'https://www.retentio.app';

/// Public web URL of a published deck; Android and iOS open it in the app when installed.
Uri sharedDeckUri(String sourceDeckId) =>
    Uri.parse('$kWebBaseUrl/decks/shared/${Uri.encodeComponent(sourceDeckId)}');

/// Opens the platform share sheet with the deck's public link; copies the link
/// to the clipboard when sharing is unavailable.
Future<void> shareDeckLink(BuildContext context, String sourceDeckId) async {
  final uri = sharedDeckUri(sourceDeckId);
  try {
    final box = context.findRenderObject()! as RenderBox;
    await SharePlus.instance.share(
      ShareParams(
        uri: uri,
        // Required on iPad, where the share sheet is a popover.
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        // Web: fail into the clipboard fallback instead of opening mailto.
        mailToFallbackEnabled: false,
      ),
    );
  } catch (e) {
    logger.e(e);
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (context.mounted) {
      AppToast.show(context, AppLocalizations.of(context)!.deckLinkCopied);
    }
  }
}
