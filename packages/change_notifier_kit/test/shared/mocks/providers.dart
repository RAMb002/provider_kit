import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:material_ui/material_ui.dart';

class ThemeProvider extends StateNotifier<ThemeData> {
  ThemeProvider() : super(ThemeData.light());

  void setDarkTheme() => state = ThemeData.dark();
  void setLightTheme() => state = ThemeData.light();
}

class DarkThemeProvider extends StateNotifier<ThemeData> {
  DarkThemeProvider() : super(ThemeData.dark());

  void setLightTheme() => state = ThemeData.light();
}
