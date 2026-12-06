/// Created on 2026/2/6
/// Description:
enum AppRoutes {
  login('/login'),
  main('/'),
  register('/register'),
  resetPassword('/reset-password'),
  verifyEmail('/verify-email'),
  appVerifyEmail('/app/verify-email'),
  study('/study'),
  discovery('/discovery'),
  discoveryDetail('/discovery/:id'),
  sharedDeck('/decks/shared/:id');

  final String path;
  const AppRoutes(this.path);

  /// Routes that can be visited without authentication.
  static const Set<String> authExemptPaths = {
    '/login',
    '/register',
    '/reset-password',
    '/verify-email',
    '/app/verify-email',
    '/discovery',
  };

  /// Normalizes paths to keep routing checks compatible with trailing slash input.
  static String normalizePath(String path) {
    if (path.isEmpty) {
      return main.path;
    }
    if (path.length > 1 && path.endsWith('/')) {
      return path.substring(0, path.length - 1);
    }
    return path;
  }

  /// Returns [from] when it is a deck page the user may return to after login.
  static String? loginReturnPath(String? from) {
    if (from == null) return null;
    final normalized = normalizePath(Uri(path: from).normalizePath().path);
    if (_isDiscoveryDetailPath(normalized)) return normalized;
    return sharedDeckRedirect(normalized);
  }

  /// Login return path from the app's `from` or the web login's `redirect`.
  static String? loginReturnPathOf(Uri uri) => loginReturnPath(
    uri.queryParameters['from'] ?? uri.queryParameters['redirect'],
  );

  static bool isAuthExemptPath(String path) {
    final normalized = normalizePath(path);
    return authExemptPaths.contains(normalized) ||
        _isDiscoveryDetailPath(normalized) ||
        _isSharedDeckPath(normalized);
  }

  /// Maps a shared deck web link (`/decks/shared/<id>`) to its discovery page.
  static String? sharedDeckRedirect(String path) {
    final normalized = normalizePath(path);
    if (!_isSharedDeckPath(normalized)) return null;
    return '/discovery/${normalized.split('/')[3]}';
  }

  static bool _isSharedDeckPath(String normalized) {
    final segments = normalized.split('/');
    return segments.length == 4 &&
        segments[1] == 'decks' &&
        segments[2] == 'shared' &&
        segments[3].isNotEmpty;
  }

  /// Matches [discoveryDetail]: `/discovery/<id>` with one non-empty segment.
  static bool _isDiscoveryDetailPath(String normalized) {
    final segments = normalized.split('/');
    return segments.length == 3 &&
        segments[1] == 'discovery' &&
        segments[2].isNotEmpty;
  }
}
