---
name: create-eme-app
description: Use whenever someone asks to create, scaffold or build a new EME app — "create an app for X", "build me an app that does Y", "start a new eme-app". Start here before writing any Flutter code. Covers the eme-app-<shortname> naming, the scaffold script that gives every app the same structure, SDK login and plugin descriptor, version control, and the approval stages that follow (tables, dashboard, input screens, publishing).
---

# Create an EME app

EME apps are Flutter apps (web by default, mobile when needed) that run on an EME server. They all have the
same structure and all use `eme_app_sdk` for login and API calls. `scripts/scaffold.sh` creates that
starting point. **Do not build it by hand or copy another app:** older apps have different layouts.

Work in stages, often over several sessions. Stages 2 and 3 each end with the user's approval.

| Stage | Result | Skill |
|---|---|---|
| 1. Scaffold | App runs, user can sign in | This one |
| 2. Tables, dashboard, input screens | The actual app | `eme-app-data-screens` |
| 3. Publish | App is online | `publish-eme-app` |

Changing the look or wording of the login: `eme-app-auth-page`.

## 1. Agree on the basics

- **Name:** `eme-app-<shortname>`, lowercase words joined by hyphens. Take the user's name or choose one that
  says what the app does (an inventory tracker is `eme-app-inventory`), and tell the user so they can change it.
- **Title:** the name users see, such as "Trail Log".
- **Platforms:** `web` unless the user wants a phone app. More can be added later.
- **Where the code lives:** the GitHub org of the server, unless the user says otherwise.

You need to be in the right eme-server: the app is created in the `plugins/` folder that holds this SDK. If the
app is for a client who has no server yet, use the server's `create-eme-server` skill first.

## 2. Run the scaffold

From the server folder:

```bash
plugins/eme-app-sdk/.agents/skills/create-eme-app/scripts/scaffold.sh <shortname> --title "App Title"
```

| Option | Default |
|---|---|
| `--title TEXT` | From the shortname |
| `--platforms web,android,ios` | `web` |
| `--org com.client` | `world.eme`. Part of the mobile app id, which cannot change after a store release |
| `--repo URL` | `eme-app-<shortname>` in the GitHub org of the server's `origin` |

The script stops if the name is taken in `plugins/` or `webapp/site/`; ask for another name and never
overwrite. It creates the app, writes `plugins/<app>.json`, adds the folder to the server's `.gitignore`, and
runs `flutter analyze` and the tests. If Flutter is missing it says so: tell the user, do not install it yourself.

## 3. The standard structure

```
lib/main.dart                      starts the SDK and the app
lib/app.dart                       MaterialApp
lib/router.dart                    routes and the login gate
lib/core/config.dart               title and server address
lib/core/api_client.dart           signed requests to mediadb
lib/core/ph.dart                   Phosphor icons (generated, do not edit)
lib/data/                          models, repository, providers
lib/features/auth/login_page.dart  page around the SDK's EmeAuthView
lib/features/shell/app_shell.dart  title bar, account menu, navigation
lib/features/home/home_page.dart   placeholder, replaced in stage 2
lib/features/<feature>/            one folder per feature
lib/theme/app_theme.dart           colors and component styles
lib/widgets/                       widgets used by several features
test/  dev.sh  build.sh  AGENTS.md  README.md
```

Keep to it. The rules for working in it are in the app's own `AGENTS.md`.

## 4. Let the user see it

With the server running on `:8080`:

```bash
cd plugins/eme-app-<shortname>
./dev.sh                    # http://localhost:3000   (-s https://host for another server)
```

The login should send a real code by email. Set the brand color in `lib/theme/app_theme.dart` now if you
know it.

## 5. Version control

The script runs `git init` with the branch `main` and sets `origin`, but commits nothing.

1. Check who commits: `git config user.name; git config user.email`. If empty, use `GIT_USER_NAME` and
   `GIT_USER_EMAIL` from the server's `.env`, or ask. Never invent an identity.
2. Suggest the first commit ("Initial scaffold"), then one after each significant change. Stay on `main`
   unless the user wants branches.
3. When the user wants it on GitHub, confirm owner, name and visibility, then:
   ```bash
   gh repo create <org>/eme-app-<shortname> --private --source . --push
   ```
   If the repo already exists: `git push -u origin main`. If the address differs from
   `plugins/<app>.json`, correct that file.
4. **Only then** commit `plugins/<app>.json` and `.gitignore` in the **server** repo. A descriptor whose repo
   does not exist breaks `bin/plugins.sh` for everyone else.

The app, the SDK and the server are three separate git repos.

## Changing the SDK

Do not edit `plugins/eme-app-sdk` to solve one app's problem. If something is missing or broken there, tell the
user, since a change affects every app.

## If the scaffold itself is wrong

Fix `templates/` or `scaffold.sh` in this skill, not only the new app. Placeholders are `{{APP_NAME}}`,
`{{PACKAGE}}`, `{{TITLE}}` and `{{DART_SDK}}`. Test by copying the SDK to an empty `ws/plugins/eme-app-sdk` in a
temporary folder and running the script there with `--repo`.
