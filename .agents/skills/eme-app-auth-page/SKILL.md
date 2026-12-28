---
name: eme-app-auth-page
description: Use when building, restyling, translating or debugging the login or sign up of an EME Flutter app — email step, one-time code boxes (paste, focus switching), resend, back, guest registration, "no account found", the splash/login redirect, or moving an older app from its own login to the SDK's. Covers EmeAuthView, EmeOtpField, EmeAuthStrings and authProvider from eme_app_sdk.
---

# The login page of an EME app

The SDK has the whole login as one widget, `EmeAuthView`. An app adds only the page around it. New apps from
`create-eme-app` already have this in `lib/features/auth/login_page.dart`:

```dart
EmeAuthView(header: Image.asset('assets/logo.png', height: 40))
```

It has no `Scaffold`, so it fits a page, card or bottom sheet. Put it in a scroll view with a maximum width of
about 400.

## What the user goes through

1. **Email.** The server emails a 6 digit code.
2. **Code.** One box per digit. Typing moves on, backspace moves back, and a code can be pasted into any box, also as
   `123 456`. It submits by itself when complete. After a wrong code the boxes empty and the user stays here.
   They can ask for a new code after 60 seconds, or go back to use a different email.
3. **Sign up**, only when the email has no account: first and last name, with the email filled in and locked. Then the
   code step. The server creates the account when the code is accepted.

After a successful login `authProvider` becomes authenticated and the redirect in `lib/router.dart` opens the app.
The view does not navigate.

## Options

| Parameter | Use |
|---|---|
| `header` | Logo or title above every step |
| `strings` | `EmeAuthStrings(...)`: any text, for wording or translation |
| `resendCooldown` | Wait before a new code, default 60 seconds |
| `codeLength` | Default 6, what the server sends |

**Looks** come from the app's theme (`lib/theme/app_theme.dart`): `colorScheme`, `inputDecorationTheme`,
`filledButtonTheme`, `textTheme`. Do not copy the widget to restyle it.

```dart
EmeAuthView(
  strings: EmeAuthStrings(
    emailTitle: 'Iniciar sesión',
    codeSentTo: (email) => 'Escribe el código que enviamos a $email.',
    resendIn: (seconds) => 'Reenviar en $seconds s',
  ),
)
```

Need only the code boxes elsewhere? Use `EmeOtpField` (`onChanged`, `onCompleted`, `onInvalidPaste`, `hasError`).
Give it a new `key` to empty it.

## Guest registration

On by default. It is a **server** setting, not an app option: `allowguestregistration` in
`plugins/mediadb/html/_site.xconf`, reported with every unknown email. To close it for one server, override it in
that server's `webapp/site/mediadb/_site.xconf`, not in the shared plugin, and clear the page cache (server
`AGENTS.md`, "After editing `.xconf` files"):

```xml
<property name="allowguestregistration">false</property>
```

The app then shows "No account found" instead of the form, and the server refuses to create the account
(`token.json` answers "Invalid or expired code").

## The gate

`lib/router.dart` reads `authProvider`:

- `isRestoring`: the stored session is being checked, show the splash. Without this, signed-in users see the login
  flash at every start.
- `isAuthenticated`: show the app.
- Otherwise: the login, keeping the requested page in `?from=`.

Sign out with `ref.read(authProvider.notifier).logout()`. The user is `ref.watch(currentUserProvider)`.

## Do not

- Write another login, token store, key handling or OTP field in an app.
- Choose what to show **inside** the login from `authProvider.status`. It becomes `authenticating` and `error`
  during requests, which throws the user back to the email step. `EmeAuthView` keeps its own step.
- Send `Authorization: Bearer`. Requests use `SignedTokenProvider.instance.headers()`; the app's `ApiClient`
  already does.

## Test

Override `authServiceProvider` with a fake, as in the app's `test/app_test.dart`. The flows themselves are tested in
the SDK: `test/eme_auth_view_test.dart` and `test/eme_otp_field_test.dart`.

| Problem | Likely cause |
|---|---|
| "email, code and publickey are required" | The page is not on https or localhost, so the browser has no key support |
| "Wrong code" at the first try | The code is single use. Look in the server log for an earlier `token.json` that succeeded |
| Works in dev, "Cannot reach the server" when published | Built with the wrong `EME_SERVER`; `build.sh` uses the page's own address |
