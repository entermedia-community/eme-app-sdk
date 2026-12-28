# {{TITLE}}

An EME app (`{{APP_NAME}}`), built with Flutter on `eme_app_sdk`.

It lives in the `plugins/` folder of an eme-server, next to `eme-app-sdk`:

```bash
bin/plugins.sh pull            # in the server folder: gets this app and the SDK
cd plugins/{{APP_NAME}}
flutter pub get
./dev.sh                       # http://localhost:3000, local server on :8080
./dev.sh -s https://host       # against another server
flutter analyze && flutter test
./build.sh --link              # publish on this server at /site/{{APP_NAME}}/
```
