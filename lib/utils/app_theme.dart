import 'package:material_ui/material_ui.dart';

class AppTheme {
  static final lightTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff176957)),
    scaffoldBackgroundColor: const Color(0xfff5f8f3),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}
