import 'package:eme_app_sdk/eme_app_sdk.dart' show DioUtil;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DioUtil.init();
  await initSdk();
  runApp(
    ProviderScope(
      // A failed request shows its error; it is not silently sent again.
      retry: (_, _) => null,
      child: const App(),
    ),
  );
}
