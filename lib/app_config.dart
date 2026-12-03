import 'package:material_ui/material_ui.dart';

class AppConfig {
  final String appTitle;
  final ThemeData? lightTheme;
  final ThemeData? darkTheme;

  const AppConfig({required this.appTitle, this.lightTheme, this.darkTheme});
}
