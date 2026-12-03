part of 'register_screen.dart';

class RegisterController {
  static const _usernameTaken = 'Username already exists';
  static const _maxUsernameAttempts = 3;
  static const _usernamePrefix = 'user';
  static const _randomUsernameLength = 10;
  static const _usernameChars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  static final _random = Random.secure();

  static Future<void> handleRegister({
    required BuildContext context,
    required String email,
    required String password,
    required Function(bool) setLoading,
    required VoidCallback onSuccess,
  }) async {
    final loc = AppLocalizations.of(context)!;

    if (email.isEmpty || password.isEmpty) {
      showSnack(context, loc.pleaseFillAllFields);
      return;
    }
    final limitMessage = AccountLimits.limitMessage(loc, secret: password);
    if (limitMessage != null) {
      showSnack(context, limitMessage);
      return;
    }

    setLoading(true);

    try {
      // The username is random so it never reveals the email, and two sign-ups
      // waiting on their links almost never pick the same one.
      var outcome = (ok: false, msg: null as String?);
      for (var attempt = 0; attempt < _maxUsernameAttempts; attempt++) {
        outcome = await _register(
          email: email,
          username: _randomUsername(),
          password: password,
        );
        if (outcome.msg != _usernameTaken || !context.mounted) break;
      }
      if (!context.mounted) return;

      if (outcome.ok) {
        showSnack(context, loc.registerSuccessCheckEmail);
        onSuccess();
      } else {
        showSnack(context, ApiErrorMessages.resolve(outcome.msg, loc));
      }
    } finally {
      if (context.mounted) setLoading(false);
    }
  }

  /// `user` plus 10 random lowercase letters or digits (36^10 combinations).
  static String _randomUsername() {
    final chars = List.generate(
      _randomUsernameLength,
      (_) => _usernameChars[_random.nextInt(_usernameChars.length)],
    );
    return '$_usernamePrefix${chars.join()}';
  }

  static Future<({bool ok, String? msg})> _register({
    required String email,
    required String username,
    required String password,
  }) async {
    try {
      final result = await AuthService.register(
        email: email,
        username: username,
        password: password,
      );
      return (ok: result?.isSuccess == true, msg: result?.msg);
    } catch (e) {
      return (ok: false, msg: rawApiErrorMessage(e));
    }
  }
}
