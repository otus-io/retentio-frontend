part of 'register_screen.dart';

/// A sign-up whose code was emailed at `sentAt`.
typedef PendingSignup = ({
  String email,
  String username,
  String password,
  String signupId,
  DateTime sentAt,
});

class RegisterController {
  static const _usernameTaken = 'Username already exists';
  static const _maxUsernameAttempts = 3;

  /// How long to reuse an emailed code. The server's 15 minutes start before its response arrives, hence the margin.
  static const _codeLifetime = Duration(minutes: 14);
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
    required ObjectRef<PendingSignup?> pending,
    String? returnTo,
  }) async {
    final loc = AppLocalizations.of(context)!;

    email = email.trim();
    if (email.isEmpty || password.isEmpty) {
      showSnack(context, loc.pleaseFillAllFields);
      return;
    }
    final limitMessage = AccountLimits.limitMessage(loc, secret: password);
    if (limitMessage != null) {
      showSnack(context, limitMessage);
      return;
    }

    Future<void> enterCode() async {
      final accountCreated = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) =>
              SignupCodeScreen(pending: pending, returnTo: returnTo),
        ),
      );
      if (accountCreated == true) onSuccess();
    }

    // Back from the code screen: the emailed code still works, and the server would refuse to send another so soon.
    final previous = pending.value;
    if (previous != null &&
        previous.email == email &&
        previous.password == password &&
        clock.now().difference(previous.sentAt) < _codeLifetime) {
      return enterCode();
    }

    setLoading(true);

    try {
      // The username is random so it never reveals the email, and two sign-ups
      // waiting on their links almost never pick the same one.
      var username = '';
      var outcome = (
        ok: false,
        msg: null as String?,
        signupId: null as String?,
      );
      for (var attempt = 0; attempt < _maxUsernameAttempts; attempt++) {
        username = _randomUsername();
        outcome = await _register(
          email: email,
          username: username,
          password: password,
        );
        if (outcome.msg != _usernameTaken || !context.mounted) break;
      }
      if (!context.mounted) return;

      final signupId = outcome.signupId;
      if (signupId != null) {
        setLoading(false);
        pending.value = (
          email: email,
          username: username,
          password: password,
          signupId: signupId,
          sentAt: clock.now(),
        );
        await enterCode();
      } else if (outcome.ok) {
        // No code: the server is older, or created the account right away.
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

  /// `signupId` is set when the server emailed a code for this sign-up.
  static Future<({bool ok, String? msg, String? signupId})> _register({
    required String email,
    required String username,
    required String password,
  }) async {
    String? signupId;
    final outcome = await _send(() async {
      final result = await AuthService.register(
        email: email,
        username: username,
        password: password,
      );
      final data = result?.data;
      if (data is Map) signupId = data['signup_id'] as String?;
      return result;
    });
    return (ok: outcome.ok, msg: outcome.msg, signupId: signupId);
  }

  static Future<({bool ok, String? msg})> _send(
    Future<ApiResponse?> Function() request,
  ) async {
    try {
      final result = await request();
      return (ok: result?.isSuccess == true, msg: result?.msg);
    } catch (e) {
      return (ok: false, msg: rawApiErrorMessage(e));
    }
  }
}
