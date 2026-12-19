import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/user_exercise.dart';
import '../../providers/app_providers.dart';
import '../analytics/progress_chart.dart';
import '../stats/workout_stats.dart';
import 'exercise_form_sheet.dart';
import 'video_player_page.dart';

class ExerciseDetailPage extends ConsumerWidget {
  const ExerciseDetailPage({super.key, required this.userExerciseId});

  final String userExerciseId;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    UserExercise userExercise,
  ) async {
    final result = await showExerciseForm(
      context,
      title: 'Editar exercício',
      exercise: userExercise.exercise,
      weight: userExercise.currentWeight,
      sets: userExercise.currentSets,
      reps: userExercise.currentReps,
      weightUnit: userExercise.weightUnit,
      runSeconds: userExercise.runSeconds,
      walkSeconds: userExercise.walkSeconds,
      totalSeconds: userExercise.totalSeconds,
      startsWithRun: userExercise.startsWithRun,
      warmupSeconds: userExercise.warmupSeconds,
      warmupIsRun: userExercise.warmupIsRun,
    );
    if (result == null || !context.mounted) return;

    final repository = ref.read(exerciseRepositoryProvider);
    try {
      // Duas gravacoes: a definicao do exercicio e os dados de treino.
      // No React a primeira era um stub com TODO — a tela dizia "sucesso"
      // e nada era salvo.
      await repository.updateExerciseDetails(
        userExercise.exercise.copyWith(
          name: result.name,
          category: result.category,
          description: result.description,
          imageUrl: result.imageUrl,
          videoUrl: result.videoUrl,
        ),
      );
      // Numa corrida os campos de carga nem aparecem no formulario: o que
      // ha para salvar sao os tempos. Antes esta tela abria o editor de
      // corrida com os valores padrao e descartava tudo ao salvar.
      if (result.isCardio) {
        await repository.updateCardioPlan(
          userExercise.id,
          runSeconds: result.runSeconds,
          walkSeconds: result.walkSeconds,
          totalSeconds: result.totalSeconds,
          startsWithRun: result.startsWithRun,
          warmupSeconds: result.warmupSeconds,
          warmupIsRun: result.warmupIsRun,
        );
      } else {
        await repository.updateTrainingData(
          userExercise.id,
          weight: result.weight,
          sets: result.sets,
          reps: result.reps,
          weightUnit: result.weightUnit,
        );
      }
      if (context.mounted) {
        AppMessenger.success(context, 'Exercício atualizado');
      }
    } catch (_) {
      if (context.mounted) {
        AppMessenger.error(context, 'Não foi possível salvar as alterações.');
      }
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    UserExercise userExercise,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Remover exercício',
      message:
          'Remover "${userExercise.exercise.name}" da sua lista? '
          'Seu histórico de treinos não será afetado.',
      confirmLabel: 'Remover',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref
          .read(exerciseRepositoryProvider)
          .deleteUserExercise(userExercise);
      if (context.mounted) {
        AppMessenger.success(context, 'Exercício removido');
        context.pop();
      }
    } catch (_) {
      if (context.mounted) {
        AppMessenger.error(context, 'Não foi possível remover.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final exercisesAsync = ref.watch(userExercisesProvider);
    final userExercise = ref.watch(userExerciseProvider(userExerciseId));
    final history = ref.watch(workoutHistoryProvider).value ?? const [];

    if (userExercise == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Exercício')),
        body:
            exercisesAsync.isLoading
                ? const Center(child: CircularProgressIndicator())
                : Padding(
                  padding: const EdgeInsets.all(24),
                  child: EmptyState(
                    icon: Icons.help_outline,
                    message: 'Exercício não encontrado.',
                    actionLabel: 'Voltar',
                    onAction: () => context.pop(),
                  ),
                ),
      );
    }

    final exercise = userExercise.exercise;
    final progressPoints = WorkoutStats.exerciseProgress(
      history,
      userExercise.id,
    );
    final sessionsWithIt =
        history
            .where(
              (w) =>
                  w.exercises.any((e) => e.userExerciseId == userExercise.id),
            )
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          exercise.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(context, ref, userExercise),
          ),
          IconButton(
            tooltip: 'Remover',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref, userExercise),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (exercise.hasImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                exercise.imageUrl,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          if (exercise.hasVideo) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder:
                          (_) => VideoPlayerPage(
                            title: exercise.name,
                            url: exercise.videoUrl,
                          ),
                    ),
                  ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Ver vídeo de execução'),
            ),
          ],
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppChip(label: exercise.category),
                    const SizedBox(width: 8),
                    AppChip(
                      label: 'Nível ${userExercise.progressLevel + 1}',
                      color: AppColors.forReps(
                        userExercise.currentReps,
                        colors.accent,
                      ),
                    ),
                  ],
                ),
                if (exercise.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    exercise.description,
                    style: TextStyle(color: colors.textMuted, height: 1.4),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    _DetailStat(
                      label: 'Carga atual',
                      value: userExercise.weightLabel,
                    ),
                    _DetailStat(
                      label: 'Série x reps',
                      value: userExercise.schemeLabel,
                    ),
                    _DetailStat(
                      label: 'Treinos',
                      value: '${sessionsWithIt.length}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Progressão',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  'A cada $kWorkoutsPerLevel treinos completos o exercício '
                  'evolui: 8 → 10 → 12 repetições e depois mais carga.',
                  style: TextStyle(fontSize: 12.5, color: colors.textMuted),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${userExercise.completedWorkouts}/$kWorkoutsPerLevel treinos',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${userExercise.progressPercent}%',
                      style: TextStyle(color: colors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AppProgressBar(value: userExercise.progressFraction),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.flag, size: 18, color: colors.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Próximo nível: ${userExercise.nextStepLabel}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _LevelTrack(current: userExercise.progressLevel),
              ],
            ),
          ),
          if (progressPoints.length >= 2) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Evolução da carga',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 180,
                    child: ProgressLineChart(
                      points: [
                        for (final point in progressPoints)
                          (x: point.date, y: point.weight),
                      ],
                      unit: userExercise.weightUnit,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Histórico deste exercício',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                if (sessionsWithIt.isEmpty)
                  Text(
                    'Ainda não há treinos registrados com este exercício.',
                    style: TextStyle(color: colors.textMuted),
                  )
                else
                  ...sessionsWithIt.take(10).map((session) {
                    final entry = session.exercises.firstWhere(
                      (e) => e.userExerciseId == userExercise.id,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            entry.isFullyCompleted
                                ? Icons.check_circle
                                : Icons.remove_circle_outline,
                            size: 18,
                            color:
                                entry.isFullyCompleted
                                    ? AppColors.success
                                    : colors.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              Fmt.date(session.startTime),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            '${entry.completedSets}/${entry.totalSets} × '
                            '${entry.reps} · '
                            '${Fmt.weightWithUnit(entry.weight, entry.weightUnit)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          if (userExercise.createdAt != null) ...[
            const SizedBox(height: 14),
            Center(
              child: Text(
                'Adicionado em ${Fmt.date(userExercise.createdAt!)}',
                style: TextStyle(fontSize: 12, color: colors.textMuted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailStat extends StatelessWidget {
  const _DetailStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: colors.textMuted)),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

/// Trilha visual dos tres niveis (8 → 10 → 12 reps).
class _LevelTrack extends StatelessWidget {
  const _LevelTrack({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const labels = ['8 reps', '10 reps', '12 reps'];
    const tints = [
      AppColors.repsBeginner,
      AppColors.repsIntermediate,
      AppColors.repsAdvanced,
    ];

    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    i == current ? tints[i] : tints[i].withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: i == current ? Colors.white : colors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
