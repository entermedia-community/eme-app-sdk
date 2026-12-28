---
name: publish-eme-app
description: Use to build, deploy, publish or update an EME Flutter app — "publish the app", "put it online", "make it available at /site/...", a blank page after deploying, or a release for Android or iOS. Covers build.sh, the base href, the webapp/site link, verifying it, and finding the public address.
---

# Publish an EME app

A web app is served by its own EME server at `/site/<app>/`. The server serves the build folder through a link:
`webapp/site/<app> -> ../../plugins/<app>/build/web`.

## Web

1. `flutter analyze` and `flutter test` must be clean.
2. In the app's folder, on the machine that runs the server:
   ```bash
   ./build.sh --link
   ```
   It builds with the right base href, checks it, and makes the link. `NAME=app ./build.sh --link` publishes at
   `/site/app/` instead. The script refuses a path that belongs to something else, so ask the user rather
   than removing it. If that path is a real folder, it may be an older app that is still in use.
3. Check both the page and the script, without logging in:
   ```bash
   for f in "" main.dart.js; do
     curl -s -o /dev/null -w "%{http_code}  $f\n" http://localhost:8080/site/<app>/$f
   done
   ```
   Both must be **200**. Then open it in a browser and sign in.

**Updating** is the same command. The link stays, and a reload shows the new version.

`build/` is not in git, so another machine (such as production) has to pull the app, run `bin/plugins.sh pull`
for the SDK, and build there. If the link is committed to the server repo, it points nowhere until that is done.

### Tell the user the public address

Give the real address, not just localhost. The server does not store it. Deployed servers are listed with their
domain in `deployed-instances.txt` (see the server's `deploy-eme-server` skill); if the server is not there, ask the user.
Confirm with `curl -sI https://<domain>/site/<app>/` before you report it. Login needs https.

### If it does not work

| Problem | Cause |
|---|---|
| Blank page, but status 200 | Wrong base href: the assets return 404. Use `build.sh`, not plain `flutter build web` |
| 404 | The link is missing or broken (`ls -l webapp/site`), or the app was not built on this machine |
| 302 or 403 | The site's `_site.xconf` asks for a login before the app loads |
| Old version still shows | Browser cache: hard reload |

## Android and iOS

Scaffold with `--platforms web,android,ios`, or add them later in the app's folder:

```bash
flutter create --platforms android,ios --org <org> .
```

Check `git status` afterwards; it must only add platform folders. A phone app has no page address to take the server
from, so always pass it:

```bash
flutter build appbundle --release --dart-define=EME_SERVER=https://<domain>
flutter build ipa --release --dart-define=EME_SERVER=https://<domain>
```

Before a first release, settle with the user: the app id (cannot change later), signing keys (kept outside
git), icons, and the store accounts. Push notifications need a Firebase project for the app; without one, everything
else works. Store submission is a step for the user.
