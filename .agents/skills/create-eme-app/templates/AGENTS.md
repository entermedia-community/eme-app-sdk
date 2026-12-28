# {{TITLE}} ({{APP_NAME}})

An EME app. Read `../eme-app-sdk/AGENTS.md` first; its rules apply here. Skills for app work are in
`../eme-app-sdk/.agents/skills/` (`eme-app-auth-page`, `eme-app-data-screens`, `publish-eme-app`).

## Structure

| Path | Content |
|---|---|
| `lib/core/` | `config.dart` (title, server address), `api_client.dart` (signed requests), `ph.dart` (icons, generated) |
| `lib/data/` | `models.dart`, `repository.dart` (mediadb reads and writes), `providers.dart` |
| `lib/features/<feature>/` | One folder per feature: its pages, widgets and state |
| `lib/theme/app_theme.dart` | All colors and component styles |
| `lib/widgets/` | Widgets shared by more than one feature |
| `lib/router.dart` | Routes and the login gate |

A new screen is a page in `lib/features/<feature>/`, a route in `lib/router.dart` and, if it is a main
section, an entry in `lib/features/shell/app_shell.dart`.

## Rules

- Sign-in is `EmeAuthView` from the SDK. No other login, token or key code, and no `Authorization: Bearer`.
- mediadb is the only database, reached through `Repository`. No mock or fallback data in `lib/`.
- State: Riverpod only. HTTP: Dio only, through `ApiClient`.
- Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Icons: `Ph.*` / `PhFill.*` from `lib/core/ph.dart`, not `Icons.*` or `CupertinoIcons.*`.
- Before finishing: `flutter analyze` and `flutter test` are clean.
