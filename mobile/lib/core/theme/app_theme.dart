import 'package:flutter/material.dart';

import 'brand_colors.dart';

/// Material theme from docs/brand.md: indigo primary, amber accent (a ThemeExtension), slate
/// neutrals, Nunito everywhere with the brand type scale.
abstract final class AppTheme {
  static const fontFamily = 'Nunito';

  static ThemeData light() => _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: Indigo.c800,
      onPrimary: Colors.white,
      primaryContainer: Indigo.c100,
      onPrimaryContainer: Indigo.c900,
      secondary: Slate.c600,
      onSecondary: Colors.white,
      secondaryContainer: Slate.c100,
      onSecondaryContainer: Slate.c900,
      tertiary: Amber.c300,
      onTertiary: Indigo.c800,
      error: Color(0xFFDC2626),
      onError: Colors.white,
      surface: Colors.white,
      onSurface: Slate.c900,
      onSurfaceVariant: Slate.c600,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Slate.c50,
      surfaceContainer: Slate.c100,
      surfaceContainerHigh: Slate.c100,
      surfaceContainerHighest: Slate.c200,
      outline: Slate.c300,
      outlineVariant: Slate.c200,
    ),
    BrandColors.light,
    focus: Indigo.c600,
  );

  static ThemeData dark() => _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: Indigo.c300,
      onPrimary: Slate.c900,
      primaryContainer: Indigo.c950,
      onPrimaryContainer: Indigo.c100,
      secondary: Slate.c400,
      onSecondary: Slate.c900,
      secondaryContainer: Slate.c800,
      onSecondaryContainer: Slate.c100,
      tertiary: Amber.c300,
      onTertiary: Indigo.c950,
      error: Color(0xFFF87171),
      onError: Slate.c900,
      surface: Slate.c900,
      onSurface: Slate.c50,
      onSurfaceVariant: Slate.c400,
      surfaceContainerLowest: Slate.c950,
      surfaceContainerLow: Slate.c900,
      surfaceContainer: Slate.c800,
      surfaceContainerHigh: Slate.c800,
      surfaceContainerHighest: Slate.c700,
      outline: Slate.c600,
      outlineVariant: Slate.c700,
    ),
    BrandColors.dark,
    focus: Indigo.c300,
  );

  /// Corner radii shared by the app's surfaces: cards and buttons 12, sheets 20, chips and search fully round.
  static const radius = 12.0;

  static ThemeData _build(ColorScheme scheme, BrandColors brand, {required Color focus}) {
    // The family is set on every style: button, chip and app-bar styles built from these would otherwise fall back
    // to the platform font.
    final text = _textTheme(scheme.onSurface).apply(fontFamily: fontFamily);
    const corners = BorderRadius.all(Radius.circular(radius));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [brand],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: scheme.outlineVariant,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        labelStyle: text.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainer),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
        constraints: const BoxConstraints(minHeight: 52),
        hintStyle: WidgetStatePropertyAll(text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        subtitleTextStyle: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        iconColor: scheme.onSurface,
        collapsedIconColor: scheme.onSurface,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        linearMinHeight: 6,
        borderRadius: const BorderRadius.all(Radius.circular(3)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
        titleTextStyle: text.titleLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: corners),
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.surface),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: corners),
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: corners),
          side: BorderSide(color: scheme.outline),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: corners,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: corners,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: corners,
          borderSide: BorderSide(color: focus, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  /// docs/brand.md §2: Display 800, H1–H3 700, body 16/1.5, small 14/1.45, caption/label 12 600.
  /// Body is never below 16 on mobile.
  static TextTheme _textTheme(Color color) => TextTheme(
    displayLarge: TextStyle(fontSize: 48, height: 1.1, fontWeight: FontWeight.w800, color: color),
    displayMedium: TextStyle(fontSize: 40, height: 1.1, fontWeight: FontWeight.w800, color: color),
    displaySmall: TextStyle(fontSize: 36, height: 1.1, fontWeight: FontWeight.w800, color: color),
    headlineLarge: TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w700, color: color),
    headlineMedium: TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700, color: color),
    headlineSmall: TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w700, color: color),
    titleLarge: TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w700, color: color),
    titleMedium: TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w700, color: color),
    titleSmall: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w600, color: color),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w400, color: color),
    bodyMedium: TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w400, color: color),
    bodySmall: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w400, color: color),
    labelLarge: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700, color: color),
    labelMedium: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w600, color: color),
    labelSmall: TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w600, color: color),
  );
}
