import 'package:eme_app_sdk/eme_app_sdk.dart' show OpenI;
import 'package:flutter/foundation.dart';

const appTitle = '{{TITLE}}';

/// Set with `--dart-define=EME_SERVER=https://host` (see dev.sh and build.sh).
const _server = String.fromEnvironment('EME_SERVER');

/// Server root without a trailing slash. A published web app is served by its
/// own EME server, so there it is the address of the page.
final String emeServer = _server.isNotEmpty
    ? _server
    : (kIsWeb && !kDebugMode ? Uri.base.origin : 'http://localhost:8080');

/// Points the SDK, which signs in and signs requests, at [emeServer].
Future<void> initSdk() => OpenI().initialize({
  'mediadb': '$emeServer/site/mediadb',
  'siteroot': emeServer,
  'catalogid': 'site/catalog',
});
