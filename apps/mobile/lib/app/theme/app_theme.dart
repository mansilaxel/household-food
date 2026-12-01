import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const brandGold = Color(0xFFF8DB84);
  static const brandApricot = Color(0xFFF6A774);
  static const brandCoral = Color(0xFFE8755A);
  static const brandCream = Color(0xFFFFF9F0);

  static const brandGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [brandGold, brandApricot, brandCoral],
  );

  static final ThemeData light = _buildTheme(
    ColorScheme.fromSeed(
      seedColor: brandCoral,
      primary: const Color(0xFFD9654A),
      secondary: const Color(0xFFE6A54B),
      surface: brandCream,
    ),
  );

  static final ThemeData dark = _buildTheme(
    ColorScheme.fromSeed(seedColor: brandCoral, brightness: Brightness.dark),
  );

  static ThemeData _buildTheme(ColorScheme colorScheme) {
    final isLight = colorScheme.brightness == Brightness.light;
    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: isLight ? brandCream : colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: isLight ? brandCream : colorScheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isLight ? Colors.white : colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? Colors.white
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isLight ? brandCream : colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
