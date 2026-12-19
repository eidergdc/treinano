import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Superficies do app, resolvidas conforme o tema claro/escuro.
/// Equivale as classes `bg-dark-*` / `text-light-*` do Tailwind, que no
/// React eram trocadas por overrides `!important` em `body.bg-white`.
@immutable
class AppSurfaces extends ThemeExtension<AppSurfaces> {
  const AppSurfaces({
    required this.background,
    required this.card,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.accent,
  });

  final Color background;
  final Color card;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color accent;

  @override
  AppSurfaces copyWith({
    Color? background,
    Color? card,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? text,
    Color? textMuted,
    Color? accent,
  }) {
    return AppSurfaces(
      background: background ?? this.background,
      card: card ?? this.card,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
    );
  }

  @override
  AppSurfaces lerp(ThemeExtension<AppSurfaces>? other, double t) {
    if (other is! AppSurfaces) return this;
    return AppSurfaces(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}

extension AppSurfacesContext on BuildContext {
  AppSurfaces get colors => Theme.of(this).extension<AppSurfaces>()!;
}

class AppTheme {
  const AppTheme._();

  /// Multiplicador de tamanho de fonte — `html[data-font-size]` no CSS antigo.
  ///
  /// Os degraus sao mais largos que os do CSS (que ia de 14 a 18px, uma
  /// diferenca de 12% mal perceptivel num celular): aqui "Pequeno" tira 15%
  /// e "Grande" acrescenta 15%, o suficiente para a escolha fazer diferenca
  /// de verdade em telas densas como a do treino.
  static double scaleFor(String fontSize) => switch (fontSize) {
    'small' => 0.85,
    'large' => 1.15,
    _ => 1.0,
  };

  static ThemeData build({required bool isDark, required Color accent}) {
    final surfaces =
        isDark
            ? AppSurfaces(
              background: AppColors.dark,
              card: AppColors.darkLighter,
              surface: AppColors.darkLight,
              surfaceAlt: AppColors.darkMedium,
              border: AppColors.darkMedium,
              text: AppColors.light,
              textMuted: AppColors.lightDarker,
              accent: accent,
            )
            : AppSurfaces(
              background: AppColors.lightBg,
              card: AppColors.lightSurface,
              surface: AppColors.lightSurfaceAlt,
              surfaceAlt: AppColors.lightBorder,
              border: AppColors.lightBorder,
              text: AppColors.lightText,
              textMuted: AppColors.lightTextMuted,
              accent: accent,
            );

    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      secondary: AppColors.secondary,
      surface: surfaces.card,
      error: AppColors.danger,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: surfaces.background,
      canvasColor: surfaces.background,
    );

    return base.copyWith(
      extensions: [surfaces],
      appBarTheme: AppBarTheme(
        backgroundColor: surfaces.card,
        foregroundColor: surfaces.text,
        elevation: 0,
        scrolledUnderElevation: 2,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surfaces.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: surfaces.border, space: 1),
      iconTheme: IconThemeData(color: surfaces.text),
      textTheme: base.textTheme.apply(
        bodyColor: surfaces.text,
        displayColor: surfaces.text,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaces.surface,
        hintStyle: TextStyle(color: surfaces.textMuted),
        labelStyle: TextStyle(color: surfaces.textMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: surfaces.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: surfaces.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: surfaces.text,
          side: BorderSide(color: surfaces.border),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaces.card,
        indicatorColor: accent.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color:
                states.contains(WidgetState.selected)
                    ? accent
                    : surfaces.textMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color:
                states.contains(WidgetState.selected)
                    ? accent
                    : surfaces.textMuted,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaces.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaces.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaces.surface,
        contentTextStyle: TextStyle(color: surfaces.text),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : null,
        ),
      ),
    );
  }
}
