import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:retentio/models/api_response.dart';
import 'package:retentio/models/shared_suggestion.dart';
import 'package:retentio/screen/deck/deck_widgets/contribution_audio.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/utils/audio_cache_utils.dart' show AudioDownloadFn;
import 'package:retentio/services/index.dart';

/// Suggestions from trusted signers for the cards of a source deck.
class SharedSuggestionService {
  static final SharedSuggestionService of = SharedSuggestionService._();
  SharedSuggestionService._();

  /// The id of the deck's single suggestion item.
  static String itemId(String deckId) => 'shared-$deckId';

  Map<String, String> _path(String deckId) => {
    'id': deckId,
    'contributionId': itemId(deckId),
  };

  /// Same-origin path of one recording; the sheet's player downloads it with
  /// the login. [rev] keeps a clip cached for an earlier suggestion out.
  static String audioPath(
    String deckId,
    SharedSuggestion item,
    String side, {
    String rev = '',
  }) {
    final query = Uri(
      queryParameters: {
        'fact_id': item.factId,
        'label': item.label,
        'aspect': 'audio',
        'side': side,
        if (rev.isNotEmpty) 'rev': rev,
      },
    ).query;
    return '/api/decks/$deckId/contributions/${itemId(deckId)}'
        '/shared-suggestions/audio?$query';
  }

  /// Cache file of one clip. The shared audio cache names files by URL path
  /// alone, and every suggestion clip has the same path, so the file name
  /// carries the whole query (fact, column, side, revision).
  static Future<String> clipCachePath(String url) async {
    final query = Uri.parse(url).query;
    // Two 32-bit FNV-1a hashes (web-safe integers) keep names short and distinct.
    var a = 0x811c9dc5;
    var b = 0x01000193;
    for (final unit in query.codeUnits) {
      a = ((a ^ unit) * 0x01000193) & 0xffffffff;
      b = ((b ^ unit) * 0x811c9dc5) & 0xffffffff;
    }
    final name = '${a.toRadixString(16)}${b.toRadixString(16)}';
    final dir = await getTemporaryDirectory();
    return p.join(dir.path, 'audio', 'suggestion_$name.mp3');
  }

  /// Downloads a suggestion clip into its own cache file; returns a playable
  /// path or null. [download] is injectable for tests.
  static Future<String?> cacheClip(String url, {AudioDownloadFn? download}) =>
      cacheContributionClip(url, download: download, cachePath: clipCachePath);

  Map<String, dynamic> _data(ApiResponse? res) {
    if (res == null || !res.isSuccess || res.data is! Map) {
      throw Exception(res?.msg ?? 'Unknown error');
    }
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Whether new suggestions are offered for the deck.
  Future<bool> getEnabled(String deckId) async {
    final res = await ApiService.get(
      Api.deckSharedFields,
      pathParams: {'id': deckId},
    );
    return _data(res)['suggestions'] != false;
  }

  Future<bool> setEnabled(String deckId, bool enabled) async {
    final res = await ApiService.put(
      Api.deckSharedFields,
      pathParams: {'id': deckId},
      body: {'suggestions': enabled},
    );
    return _data(res)['suggestions'] != false;
  }

  Future<SharedSuggestionPage> list(String deckId, {String cursor = ''}) async {
    final res = await ApiService.get(
      Api.deckSharedSuggestions,
      pathParams: _path(deckId),
      queryParams: cursor.isEmpty ? null : {'cursor': cursor},
    );
    return SharedSuggestionPage.fromJson(_data(res));
  }

  /// [scope] is `{scope: all}`, `{scope: fact, fact_id}` or a suggestion's
  /// [SharedSuggestion.scope].
  Future<SharedAcceptResult> accept(
    String deckId,
    Map<String, dynamic> scope,
  ) async {
    final res = await ApiService.post(
      Api.deckSharedSuggestionsAccept,
      pathParams: _path(deckId),
      body: scope,
    );
    return SharedAcceptResult.fromJson(_data(res));
  }

  /// Returns how many entries were dismissed.
  Future<int> dismiss(String deckId, Map<String, dynamic> scope) async {
    final res = await ApiService.post(
      Api.deckSharedSuggestionsDismiss,
      pathParams: _path(deckId),
      body: scope,
    );
    return (_data(res)['dismissed'] as num?)?.toInt() ?? 0;
  }
}
