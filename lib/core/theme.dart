import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const _seed = Color(0xFF2563EB); // blue

  static final light = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: _seed,
    brightness: Brightness.light,
  );

  static final dark = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: _seed,
    brightness: Brightness.dark,
  );
}
