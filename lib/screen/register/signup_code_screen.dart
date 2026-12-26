part of 'register_screen.dart';

const _kCodeLength = 6;

/// The server sends at most one sign-up email per address in this time.
const _kResendWaitSeconds = 60;

/// Finishes a sign-up with the code emailed for it, then logs in. Pops `true` when the account exists but the login
/// has to be done by hand.
class SignupCodeScreen extends HookWidget {
  const SignupCodeScreen({
    super.key,
    required this.email,
    required this.username,
    required this.password,
    required this.signupId,
    this.returnTo,
  });

  final String email;
  final String username;
  final String password;
  final String signupId;
  final String? returnTo;

  @override
  Widget build(BuildContext context) {
    final codeController = useTextEditingController();
    final currentSignupId = useState(signupId);
    final isVerifying = useState(false);
    final isResending = useState(false);
    final error = useState<String?>(null);
    final resendWait = useState(_kResendWaitSeconds);
    final resendAt = useRef(clock.fromNow(seconds: _kResendWaitSeconds));

    useEffect(() {
      final timer = Timer.periodic(const Duration(seconds: 1), (_) {
        // From the clock, as ticks stop while the app is suspended (e.g. while the user reads the email).
        final left = resendAt.value.difference(clock.now()).inMilliseconds;
        resendWait.value = (left / 1000).ceil().clamp(0, _kResendWaitSeconds);
      });
      return timer.cancel;
    }, const []);

    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    Future<void> verify() async {
      if (isVerifying.value || isResending.value) return;
      final code = codeController.text;
      if (code.length != _kCodeLength) {
        error.value = loc.signupCodeIncomplete;
        return;
      }
      error.value = null;
      isVerifying.value = true;
      final outcome = await RegisterController._send(
        () => AuthService.verifySignupCode(
          signupId: currentSignupId.value,
          code: code,
        ),
      );
      if (!context.mounted) return;
      if (!outcome.ok) {
        isVerifying.value = false;
        error.value = ApiErrorMessages.resolve(outcome.msg, loc);
        return;
      }
      final login = await AuthService.loginByAuthBloc(
        username: email,
        password: password,
      );
      if (!context.mounted) return;
      if (login['token'] == null) {
        showSnack(context, loc.verifyEmailSuccess);
        Navigator.of(context).pop(true);
        return;
      }
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(selectedTabIndexProvider.notifier).setIndex(0);
      context.go(returnTo ?? AppRoutes.main.path);
    }

    Future<void> resend() async {
      error.value = null;
      isResending.value = true;
      final outcome = await RegisterController._register(
        email: email,
        username: username,
        password: password,
      );
      if (!context.mounted) return;
      isResending.value = false;
      final newSignupId = outcome.signupId;
      if (newSignupId != null) {
        currentSignupId.value = newSignupId;
        codeController.clear();
        resendWait.value = _kResendWaitSeconds;
        resendAt.value = clock.fromNow(seconds: _kResendWaitSeconds);
        showSnack(context, loc.signupCodeResent);
        return;
      }
      // The random username is only taken once the emailed link created this very account.
      error.value = outcome.msg == RegisterController._usernameTaken
          ? loc.verifyEmailAccountExists
          : ApiErrorMessages.resolve(outcome.msg, loc);
    }

    // Leaving mid-request would create the account without logging in.
    return PopScope(
      canPop: !isVerifying.value,
      child: Scaffold(
        appBar: AppBar(title: Text(loc.verifyEmailTitle)),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(_kContentPadding),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _kCardMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      loc.signupCodeTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: _kSubtitleSpacing),
                    Text(
                      loc.signupCodeSentTo(email),
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: _kIntroSpacing),
                    AppInput(
                      controller: codeController,
                      label: loc.signupCodeLabel,
                      errorText: error.value,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      // Runs before maxLength, so a pasted "123 456" keeps all its digits.
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      maxLength: _kCodeLength,
                      onChanged: (value) {
                        if (value.length == _kCodeLength) verify();
                      },
                    ),
                    const SizedBox(height: _kPrimaryButtonTopSpacing),
                    AppButton(
                      label: loc.signupCodeSubmit,
                      variant: AppButtonVariant.primary,
                      size: AppButtonSize.lg,
                      fullWidth: true,
                      isLoading: isVerifying.value,
                      onPressed: isVerifying.value || isResending.value
                          ? null
                          : verify,
                    ),
                    const SizedBox(height: _kBottomActionSpacing),
                    AppButton(
                      label: resendWait.value > 0
                          ? loc.signupCodeResendIn(resendWait.value)
                          : loc.signupCodeResend,
                      variant: AppButtonVariant.ghost,
                      fullWidth: true,
                      isLoading: isResending.value,
                      onPressed:
                          resendWait.value > 0 ||
                              isVerifying.value ||
                              isResending.value
                          ? null
                          : resend,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
