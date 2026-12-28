import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/auth_provider.dart';
import 'eme_otp_field.dart';

/// All wording of [EmeAuthView]. Override any of it to rename or translate.
class EmeAuthStrings {
  const EmeAuthStrings({
    this.emailTitle = 'Sign in',
    this.emailSubtitle = 'We will email you a 6 digit sign-in code.',
    this.emailLabel = 'Email',
    this.sendCode = 'Continue',
    this.invalidEmail = 'Enter a valid email address',
    this.codeTitle = 'Check your email',
    this.codeSentTo = _codeSentTo,
    this.verify = 'Sign in',
    this.incompleteCode = 'Enter the full code from your email',
    this.invalidPaste = 'The pasted text is not a valid code',
    this.wrongCode = 'That code did not work',
    this.resend = 'Resend code',
    this.resendIn = _resendIn,
    this.changeEmail = 'Use a different email',
    this.signUpTitle = 'Create your account',
    this.signUpSubtitle =
        'There is no account for this email yet. Tell us your name to create one.',
    this.firstNameLabel = 'First name',
    this.lastNameLabel = 'Last name',
    this.signUp = 'Create account',
    this.missingName = 'Enter your first and last name',
    this.closedTitle = 'No account found',
    this.closedMessage = _closedMessage,
    this.sendFailed = 'Could not send the code',
    this.digitLabel = _digitLabel,
  });

  final String emailTitle;
  final String emailSubtitle;
  final String emailLabel;
  final String sendCode;
  final String invalidEmail;
  final String codeTitle;
  final String Function(String email) codeSentTo;
  final String verify;
  final String incompleteCode;
  final String invalidPaste;
  final String wrongCode;
  final String resend;
  final String Function(int seconds) resendIn;
  final String changeEmail;
  final String signUpTitle;
  final String signUpSubtitle;
  final String firstNameLabel;
  final String lastNameLabel;
  final String signUp;
  final String missingName;
  final String closedTitle;
  final String Function(String email) closedMessage;
  final String sendFailed;
  final String Function(int position, int length) digitLabel;

  static String _codeSentTo(String email) =>
      'Enter the code we sent to $email.';
  static String _resendIn(int seconds) => 'Resend code in ${seconds}s';
  static String _closedMessage(String email) =>
      'There is no account for $email and this server does not accept new '
      'sign ups. Ask an administrator to add you.';
  static String _digitLabel(int position, int length) =>
      'Digit $position of $length';
}

enum _Step { email, code, signUp, closed }

/// The sign-in form of every EME app: email, emailed one-time code, and a
/// sign up form (first and last name) when the email has no account and the
/// server allows guest registration.
///
/// It drives [authProvider]; the app only decides what to show once
/// `authProvider` is authenticated. The view has no `Scaffold`, so an app can
/// place it in a page, card or sheet.
class EmeAuthView extends ConsumerStatefulWidget {
  const EmeAuthView({
    super.key,
    this.header,
    this.strings = const EmeAuthStrings(),
    this.codeLength = 6,
    this.resendCooldown = const Duration(seconds: 60),
  });

  /// Shown above the form in every step, for example the app's logo.
  final Widget? header;
  final EmeAuthStrings strings;
  final int codeLength;

  /// How long the user waits before asking for another code.
  final Duration resendCooldown;

  @override
  ConsumerState<EmeAuthView> createState() => _EmeAuthViewState();
}

class _EmeAuthViewState extends ConsumerState<EmeAuthView> {
  final _email = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();

  // The step is kept here, not read from authProvider: its status becomes
  // `authenticating` or `error` during a request, which would drop the user
  // back to the email form.
  var _step = _Step.email;
  var _busy = false;
  String? _error;

  var _code = '';
  var _otpGeneration = 0; // a new key empties the code boxes

  /// Set while signing up. The account does not exist until the code is
  /// accepted, so the names have to be sent again with every new code.
  bool _signingUp = false;

  Timer? _timer;
  var _secondsLeft = 0;

  EmeAuthStrings get _strings => widget.strings;
  AuthNotifier get _auth => ref.read(authProvider.notifier);

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    _email.text = auth.email ?? '';
    // The page was rebuilt while a code was on its way.
    if (auth.isCodeSent && _email.text.isNotEmpty) _step = _Step.code;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _secondsLeft = widget.resendCooldown.inSeconds;
    if (_secondsLeft <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  void _clearCode() {
    _code = '';
    _otpGeneration++;
  }

  Future<void> _submitEmail() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)) {
      setState(() => _error = _strings.invalidEmail);
      return;
    }
    _signingUp = false;
    await _requestCode();
  }

  Future<void> _submitSignUp() async {
    if (_firstName.text.trim().isEmpty || _lastName.text.trim().isEmpty) {
      setState(() => _error = _strings.missingName);
      return;
    }
    _signingUp = true;
    await _requestCode();
  }

  /// Sends a first or a new code to the current email.
  Future<void> _requestCode() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final email = _email.text.trim();
    final result = _signingUp
        ? await _auth.registerAndSendCode(
            email: email,
            firstName: _firstName.text.trim(),
            lastName: _lastName.text.trim(),
          )
        : await _auth.sendUserCode(email: email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.isSuccess) {
        _step = _Step.code;
        _clearCode();
        _startCooldown();
      } else if (result.isNoUser) {
        _step = result.allowGuestRegistration ? _Step.signUp : _Step.closed;
      } else {
        _error = _messageOr(result.errorMessage, _strings.sendFailed);
      }
    });
  }

  Future<void> _submitCode() async {
    if (_busy) return;
    if (_code.length < widget.codeLength) {
      setState(() => _error = _strings.incompleteCode);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _auth.loginWithCode(
      email: _email.text.trim(),
      code: _code,
    );
    // On success the app replaces this view when authProvider changes.
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!result.isSuccess) {
        _error = _messageOr(result.errorMessage, _strings.wrongCode);
        _clearCode();
      }
    });
  }

  void _backToEmail() {
    _timer?.cancel();
    _auth.resetFlow();
    setState(() {
      _step = _Step.email;
      _signingUp = false;
      _error = null;
      _secondsLeft = 0;
      _clearCode();
    });
  }

  static String _messageOr(String? message, String fallback) =>
      message == null || message.trim().isEmpty ? fallback : message;

  @override
  Widget build(BuildContext context) {
    final email = _email.text.trim();
    final (title, subtitle) = switch (_step) {
      _Step.email => (_strings.emailTitle, _strings.emailSubtitle),
      _Step.code => (_strings.codeTitle, _strings.codeSentTo(email)),
      _Step.signUp => (_strings.signUpTitle, _strings.signUpSubtitle),
      _Step.closed => (_strings.closedTitle, _strings.closedMessage(email)),
    };
    final theme = Theme.of(context);

    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.header != null) ...[
            widget.header!,
            const SizedBox(height: 24),
          ],
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ...switch (_step) {
            _Step.email => _emailFields(),
            _Step.code => _codeFields(),
            _Step.signUp => _signUpFields(),
            _Step.closed => const <Widget>[],
          },
          if (_error != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ],
          ..._actions(),
        ],
      ),
    );
  }

  List<Widget> _emailFields() => [
    TextField(
      key: const ValueKey('eme-auth-email'),
      controller: _email,
      autofocus: true,
      enabled: !_busy,
      autocorrect: false,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.email],
      decoration: InputDecoration(labelText: _strings.emailLabel),
      onSubmitted: (_) => _submitEmail(),
    ),
  ];

  List<Widget> _codeFields() => [
    EmeOtpField(
      key: ValueKey('eme-auth-otp-$_otpGeneration'),
      length: widget.codeLength,
      enabled: !_busy,
      hasError: _error != null,
      digitLabel: _strings.digitLabel,
      onChanged: (code) {
        _code = code;
        if (_error != null && code.isNotEmpty) setState(() => _error = null);
      },
      onCompleted: (_) => _submitCode(),
      onInvalidPaste: () => setState(() => _error = _strings.invalidPaste),
    ),
  ];

  List<Widget> _signUpFields() => [
    TextFormField(
      key: const ValueKey('eme-auth-signup-email'),
      initialValue: _email.text.trim(),
      readOnly: true,
      canRequestFocus: false,
      decoration: InputDecoration(labelText: _strings.emailLabel),
    ),
    const SizedBox(height: 12),
    TextField(
      key: const ValueKey('eme-auth-first-name'),
      controller: _firstName,
      autofocus: true,
      enabled: !_busy,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.givenName],
      decoration: InputDecoration(labelText: _strings.firstNameLabel),
    ),
    const SizedBox(height: 12),
    TextField(
      key: const ValueKey('eme-auth-last-name'),
      controller: _lastName,
      enabled: !_busy,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.familyName],
      decoration: InputDecoration(labelText: _strings.lastNameLabel),
      onSubmitted: (_) => _submitSignUp(),
    ),
  ];

  List<Widget> _actions() {
    final (label, submit) = switch (_step) {
      _Step.email => (_strings.sendCode, _submitEmail),
      _Step.code => (_strings.verify, _submitCode),
      _Step.signUp => (_strings.signUp, _submitSignUp),
      _Step.closed => (null, null),
    };
    return [
      if (label != null) ...[
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : submit,
          child: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(label),
        ),
      ],
      if (_step == _Step.code) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy || _secondsLeft > 0 ? null : _requestCode,
          child: Text(
            _secondsLeft > 0
                ? _strings.resendIn(_secondsLeft)
                : _strings.resend,
          ),
        ),
      ],
      if (_step != _Step.email) ...[
        const SizedBox(height: 4),
        TextButton(
          onPressed: _busy ? null : _backToEmail,
          child: Text(_strings.changeEmail),
        ),
      ],
    ];
  }
}
