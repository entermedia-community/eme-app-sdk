import 'dart:async';

import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Server double: knows one account and accepts one code.
class FakeAuthService implements IAuthService {
  final sent = <({String email, String? first, String? last})>[];
  final logins = <String>[];
  bool registrationOpen = true;
  Completer<void>? holdLogin;
  String? sendError;

  @override
  Future<SendUserCodeResult> sendUserCode({
    required String email,
    String? firstName,
    String? lastName,
  }) async {
    sent.add((email: email, first: firstName, last: lastName));
    if (sendError != null) {
      return SendUserCodeResult(
        status: SendUserCodeStatus.error,
        errorMessage: sendError,
      );
    }
    final known = email == 'known@example.com' || firstName != null;
    return SendUserCodeResult(
      status: known ? SendUserCodeStatus.ok : SendUserCodeStatus.nouser,
      email: email,
      allowGuestRegistration: registrationOpen,
    );
  }

  @override
  Future<LoginResult> loginWithCode({
    required String email,
    required String code,
  }) async {
    logins.add('$email:$code');
    await holdLogin?.future;
    return code == '123456'
        ? LoginResult(
            isSuccess: true,
            token: 'token',
            user: EmUser.fromJson({'id': 'u1', 'email': email}),
          )
        : const LoginResult(isSuccess: false, errorMessage: 'Wrong code');
  }

  @override
  Future<EmUser?> checkAuthSession() async => null;
  @override
  Future<String?> getAuthToken() async => null;
  @override
  Future<FirebaseCredentials?> getFirebaseCredentials() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAuthService service;

  setUp(() => service = FakeAuthService());

  Future<void> pumpView(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, _) => ref.watch(authProvider).isAuthenticated
                  ? const Text('HOME')
                  : const SingleChildScrollView(child: EmeAuthView()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submitEmail(WidgetTester tester, String email) async {
    await tester.enterText(find.byKey(const ValueKey('eme-auth-email')), email);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump();
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(
      find
          .descendant(
            of: find.byType(EmeOtpField),
            matching: find.byType(TextField),
          )
          .first,
      code,
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> signUp(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('eme-auth-first-name')),
      'Ada',
    );
    await tester.enterText(
      find.byKey(const ValueKey('eme-auth-last-name')),
      'Lovelace',
    );
    await tester.tap(find.text('Create account'));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('email then code signs in', (tester) async {
    await pumpView(tester);
    await submitEmail(tester, 'known@example.com');
    expect(find.text('Check your email'), findsOneWidget);
    await enterCode(tester, '123456');
    await tester.pumpAndSettle();
    expect(service.logins, ['known@example.com:123456']);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('rejects an invalid email without calling the server', (
    tester,
  ) async {
    await pumpView(tester);
    await submitEmail(tester, 'nope');
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(service.sent, isEmpty);
  });

  testWidgets('a send failure is shown on the email step', (tester) async {
    service.sendError = 'Mail server is down';
    await pumpView(tester);
    await submitEmail(tester, 'known@example.com');
    expect(find.text('Mail server is down'), findsOneWidget);
    expect(find.byKey(const ValueKey('eme-auth-email')), findsOneWidget);
  });

  testWidgets('stays on the code step while verifying and after a wrong code', (
    tester,
  ) async {
    service.holdLogin = Completer();
    await pumpView(tester);
    await submitEmail(tester, 'known@example.com');
    await enterCode(tester, '000000');
    expect(find.byType(EmeOtpField), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    service.holdLogin!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Wrong code'), findsOneWidget);
    expect(find.byType(EmeOtpField), findsOneWidget);
    expect(find.text('0'), findsNothing); // emptied for a retry

    await enterCode(tester, '123456');
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('resend waits for the cooldown', (tester) async {
    await pumpView(tester);
    await submitEmail(tester, 'known@example.com');
    await tester.tap(find.text('Resend code in 60s'));
    expect(service.sent, hasLength(1));

    await tester.pump(const Duration(seconds: 60));
    await tester.tap(find.text('Resend code'));
    await tester.pump();
    await tester.pump();
    expect(service.sent, hasLength(2));
    expect(find.text('Resend code in 60s'), findsOneWidget);
  });

  testWidgets('back returns to the email step with the email kept', (
    tester,
  ) async {
    await pumpView(tester);
    await submitEmail(tester, 'known@example.com');
    await tester.tap(find.text('Use a different email'));
    await tester.pump();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('known@example.com'), findsOneWidget);
  });

  testWidgets('an unknown email signs up, and resend sends the names again', (
    tester,
  ) async {
    await pumpView(tester);
    await submitEmail(tester, 'new@example.com');
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('new@example.com'), findsOneWidget); // prefilled

    await tester.tap(find.text('Create account'));
    await tester.pump();
    expect(find.text('Enter your first and last name'), findsOneWidget);

    await signUp(tester);
    expect(find.text('Check your email'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    await tester.tap(find.text('Resend code'));
    await tester.pump();
    await tester.pump();
    expect(service.sent.last, (
      email: 'new@example.com',
      first: 'Ada',
      last: 'Lovelace',
    ));
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('another email after signing up does not reuse the names', (
    tester,
  ) async {
    await pumpView(tester);
    await submitEmail(tester, 'new@example.com');
    await signUp(tester);
    await tester.tap(find.text('Use a different email'));
    await tester.pump();
    await submitEmail(tester, 'known@example.com');
    expect(service.sent.last.first, isNull);
  });

  testWidgets('closed registration shows no sign up form', (tester) async {
    service.registrationOpen = false;
    await pumpView(tester);
    await submitEmail(tester, 'new@example.com');
    expect(find.text('No account found'), findsOneWidget);
    expect(find.byKey(const ValueKey('eme-auth-first-name')), findsNothing);
    await tester.tap(find.text('Use a different email'));
    await tester.pump();
    expect(find.byKey(const ValueKey('eme-auth-email')), findsOneWidget);
  });

  test('registration is open unless the server closes it', () {
    SendUserCodeResult parse(Map<String, dynamic> extra) =>
        SendUserCodeResult.fromJson({
          'response': {'status': 'nouser', ...extra},
        });
    expect(parse({}).allowGuestRegistration, isTrue);
    for (final closed in [false, 'false']) {
      expect(
        parse({'allowguestregistration': closed}).allowGuestRegistration,
        isFalse,
      );
    }
  });
}
