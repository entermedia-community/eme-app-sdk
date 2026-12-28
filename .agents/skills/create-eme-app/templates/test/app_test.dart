import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:{{PACKAGE}}/app.dart';
import 'package:{{PACKAGE}}/features/home/home_page.dart';
import 'package:{{PACKAGE}}/features/shell/app_shell.dart';

class FakeAuthService implements IAuthService {
  FakeAuthService({this.user});

  EmUser? user;

  @override
  Future<EmUser?> checkAuthSession() async => user;
  @override
  Future<String?> getAuthToken() async => user == null ? null : 'token';
  @override
  Future<FirebaseCredentials?> getFirebaseCredentials() async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> pumpApp(WidgetTester tester, {EmUser? user}) async {
  tester.view.physicalSize = const Size(480, 900); // a phone
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(FakeAuthService(user: user)),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a signed-out user gets the login', (tester) async {
    await pumpApp(tester);
    expect(find.byType(EmeAuthView), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('a signed-in user gets the home page', (tester) async {
    await pumpApp(
      tester,
      user: EmUser.fromJson({'id': 'ada', 'email': 'ada@example.com'}),
    );
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.textContaining('ada@example.com'), findsOneWidget);
  });
}
