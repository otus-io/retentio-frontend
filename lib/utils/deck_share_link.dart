import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

const String kWebBaseUrl = 'https://web.retentio.app';

/// Public web URL of a published deck; opens the app when installed.
Uri sharedDeckUri(String sourceDeckId) =>
    Uri.parse('$kWebBaseUrl/decks/shared/${Uri.encodeComponent(sourceDeckId)}');

/// Opens the platform share sheet with the deck's public link.
Future<void> shareDeckLink(BuildContext context, String sourceDeckId) async {
  final box = context.findRenderObject()! as RenderBox;
  await SharePlus.instance.share(
    ShareParams(
      uri: sharedDeckUri(sourceDeckId),
      // Required on iPad, where the share sheet is a popover.
      sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
    ),
  );
}
