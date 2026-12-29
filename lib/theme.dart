import 'package:flutter/material.dart';

ThemeData appTheme(Brightness brightness) {
  final c = ColorScheme.fromSeed(
      seedColor: const Color(0xFF12855F), brightness: brightness);
  return ThemeData(
    colorScheme: c,
    scaffoldBackgroundColor: c.surface,
    appBarTheme: AppBarTheme(backgroundColor: c.surface),
    listTileTheme: ListTileThemeData(
      tileColor: c.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: c.surface, width: 5),
      ),
    ),
  );
}