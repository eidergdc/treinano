import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../stats/workout_stats.dart';

enum SuggestionPriority { high, medium, low }

/// Para onde o botao da sugestao leva.
enum SuggestionAction { startWorkout, openExercises, openExercise, none }

@immutable
class Suggestion {
  const Suggestion({
    required this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.icon,
    required this.color,
    required this.actionLabel,
    required this.action,
    this.targetId,
  });

  final String id;
  final String title;
  final String description;
  final SuggestionPriority priority;
  final IconData icon;
  final Color color;
  final String actionLabel;
  final SuggestionAction action;

  /// Id do `user_exercise` quando a sugestao aponta para um exercicio.
  final String? targetId;
}

/// Porta o `SmartSuggestions.jsx`.
///
/// A versao do React lia `progress_level` e `completed_workouts`, campos que
/// os documentos gravados pelo proprio app nao tinham — entao as duas
/// primeiras sugestoes (as mais uteis) praticamente nunca apareciam.
List<Suggestion> buildSuggestions({
  required List<UserExercise> exercises,
  required List<WorkoutSession> history,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final suggestions = <Suggestion>[];

  for (final exercise in exercises) {
    // Pronto para subir a carga.
    if (exercise.progressLevel == 2 && exercise.completedWorkouts >= 8) {
      final next = exercise.currentWeight + exercise.weightIncrement;
      final rounded =
          next == next.roundToDouble()
              ? next.toStringAsFixed(0)
              : next.toStringAsFixed(1);
      suggestions.add(
        Suggestion(
          id: 'weight-increase-${exercise.id}',
          title: 'Hora de aumentar o peso!',
          description:
              '${exercise.exercise.name}: você está dominando ${exercise.schemeLabel}. '
              'Que tal ir para $rounded ${exercise.weightUnit} e voltar ao ${exercise.currentSets}x8?',
          priority: SuggestionPriority.high,
          icon: Icons.trending_up,
          color: AppColors.success,
          actionLabel: 'Ver exercício',
          action: SuggestionAction.openExercise,
          targetId: exercise.id,
        ),
      );
    }

    // Faltam poucos treinos para evoluir.
    if (exercise.completedWorkouts >= 7 &&
        exercise.completedWorkouts < kWorkoutsPerLevel) {
      final missing = kWorkoutsPerLevel - exercise.completedWorkouts;
      suggestions.add(
        Suggestion(
          id: 'progression-${exercise.id}',
          title: 'Quase evoluindo!',
          description:
              '${exercise.exercise.name}: ${missing == 1 ? 'falta apenas 1 treino' : 'faltam apenas $missing treinos'} '
              'para o próximo nível (${exercise.nextStepLabel}).',
          priority: SuggestionPriority.medium,
          icon: Icons.track_changes,
          color: AppColors.orange,
          actionLabel: 'Continuar treinando',
          action: SuggestionAction.startWorkout,
        ),
      );
    }
  }

  // Possivel plato: os 3 treinos mais recentes bem mais curtos que a media.
  final recent = history.take(10).toList();
  if (recent.length >= 5) {
    final average = WorkoutStats.totalSeconds(recent) / recent.length;
    final lastThree = recent.take(3).toList();
    final recentAverage = WorkoutStats.totalSeconds(lastThree) / 3;
    if (average > 0 && recentAverage < average * 0.8) {
      suggestions.add(
        const Suggestion(
          id: 'plateau-warning',
          title: 'Possível platô',
          description:
              'Seus treinos estão mais curtos que o normal. Considere variar '
              'os exercícios ou aumentar a intensidade.',
          priority: SuggestionPriority.high,
          icon: Icons.warning_amber_rounded,
          color: AppColors.danger,
          actionLabel: 'Ver exercícios',
          action: SuggestionAction.openExercises,
        ),
      );
    }
  }

  // Tempo sem treinar.
  final daysSince = WorkoutStats.daysSinceLastWorkout(history, now: reference);
  if (daysSince >= 3) {
    suggestions.add(
      Suggestion(
        id: 'rest-reminder',
        title: 'Hora de voltar aos treinos!',
        description:
            'Você não treina há $daysSince dias. Que tal retomar hoje?',
        priority: SuggestionPriority.medium,
        icon: Icons.bolt,
        color: AppColors.primary,
        actionLabel: 'Iniciar treino',
        action: SuggestionAction.startWorkout,
      ),
    );
  }

  // Falta de variedade: ultimos treinos sempre no mesmo grupo.
  final recentCategories =
      history
          .take(5)
          .map((w) => w.category)
          .where((c) => c.isNotEmpty)
          .toList();
  final uniqueCategories = recentCategories.toSet();
  if (recentCategories.length >= 3 && uniqueCategories.length == 1) {
    suggestions.add(
      Suggestion(
        id: 'variety-suggestion',
        title: 'Varie seus treinos',
        description:
            'Você tem treinado muito ${uniqueCategories.first}. Que tal trabalhar '
            'outros grupos musculares?',
        priority: SuggestionPriority.low,
        icon: Icons.fitness_center,
        color: const Color(0xFF6F42C1),
        actionLabel: 'Ver exercícios',
        action: SuggestionAction.openExercises,
      ),
    );
  }

  // Performance em alta.
  if (history.length >= 10) {
    final last5 = history.take(5).toList();
    final previous5 = history.skip(5).take(5).toList();
    final recentAverage = WorkoutStats.totalSeconds(last5) / 5;
    final previousAverage = WorkoutStats.totalSeconds(previous5) / 5;
    if (previousAverage > 0 && recentAverage > previousAverage * 1.2) {
      suggestions.add(
        const Suggestion(
          id: 'performance-improvement',
          title: 'Performance melhorando!',
          description:
              'Seus treinos estão mais longos e intensos que antes. Continue assim!',
          priority: SuggestionPriority.low,
          icon: Icons.auto_graph,
          color: AppColors.secondary,
          actionLabel: 'Ver analytics',
          action: SuggestionAction.none,
        ),
      );
    }
  }

  const order = {
    SuggestionPriority.high: 0,
    SuggestionPriority.medium: 1,
    SuggestionPriority.low: 2,
  };
  suggestions.sort((a, b) => order[a.priority]!.compareTo(order[b.priority]!));

  return suggestions.take(4).toList();
}

final suggestionsProvider = Provider<List<Suggestion>>((ref) {
  return buildSuggestions(
    exercises: ref.watch(userExercisesProvider).value ?? const [],
    history: ref.watch(workoutHistoryProvider).value ?? const [],
  );
});
