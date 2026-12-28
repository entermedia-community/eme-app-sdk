import 'package:material_ui/material_ui.dart';

/// The app's look. Pages take colors and text styles from `Theme.of(context)`,
/// never fixed values, so a rebrand only touches this file.
abstract final class AppTheme {
  static const seed = Color(0xFF1F9D45);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: brightness),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
  );
}
