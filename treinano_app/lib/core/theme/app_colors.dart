import 'package:flutter/material.dart';

/// Paleta portada 1:1 do `tailwind.config.js` do app React.
class AppColors {
  const AppColors._();

  // Accent padrao (primary.DEFAULT no Tailwind)
  static const Color primary = Color(0xFFFF4500);
  static const Color primaryDark = Color(0xFFCC3700);
  static const Color primaryLight = Color(0xFFFF6A33);

  static const Color secondary = Color(0xFF4A90E2);
  static const Color secondaryDark = Color(0xFF3A72B4);
  static const Color secondaryLight = Color(0xFF6BA5E7);

  // Superficies do tema escuro
  static const Color dark = Color(0xFF121212);
  static const Color darkLighter = Color(0xFF1E1E1E);
  static const Color darkLight = Color(0xFF2D2D2D);
  static const Color darkMedium = Color(0xFF3D3D3D);

  // Texto do tema escuro
  static const Color light = Color(0xFFF5F5F5);
  static const Color lightDarker = Color(0xFFA3A3A3);

  // Superficies do tema claro (do bloco `body.bg-white` em index.css)
  static const Color lightBg = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF8F9FA);
  static const Color lightSurfaceAlt = Color(0xFFE5E7EB);
  static const Color lightBorder = Color(0xFFD1D5DB);
  static const Color lightText = Color(0xFF1F2937);
  static const Color lightTextMuted = Color(0xFF6B7280);

  // Semanticas (mesmos hex usados nos toasts/badges do React)
  static const Color success = Color(0xFF28A745);
  static const Color warning = Color(0xFFFFC107);
  static const Color danger = Color(0xFFDC3545);
  static const Color orange = Color(0xFFFD7E14);

  // Cores de progressao (8 / 10 / 12 reps)
  static const Color repsBeginner = Color(0xFFF59E0B); // amber-500
  static const Color repsIntermediate = Color(0xFF3B82F6); // blue-500
  static const Color repsAdvanced = Color(0xFF10B981); // emerald-500

  /// Cor de destaque por faixa de repeticoes, igual ao
  /// `getRepColorClass` do DraggableExerciseList.jsx.
  static Color forReps(int reps, Color fallback) {
    if (reps >= 12) return repsAdvanced;
    if (reps >= 10) return repsIntermediate;
    if (reps >= 8) return repsBeginner;
    return fallback;
  }

  /// As 8 cores de destaque oferecidas na tela de Configuracoes.
  static const List<({String name, Color color})> accents = [
    (name: 'Laranja', color: Color(0xFFFF4500)),
    (name: 'Azul', color: Color(0xFF4A90E2)),
    (name: 'Verde', color: Color(0xFF28A745)),
    (name: 'Roxo', color: Color(0xFF6F42C1)),
    (name: 'Rosa', color: Color(0xFFE91E63)),
    (name: 'Vermelho', color: Color(0xFFDC3545)),
    (name: 'Amarelo', color: Color(0xFFFFC107)),
    (name: 'Ciano', color: Color(0xFF17A2B8)),
  ];
}
