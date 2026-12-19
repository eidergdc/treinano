import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../achievements/achievements.dart';
import '../exercises/exercise_card.dart';
import '../stats/workout_stats.dart';
import '../workout/active_workout_controller.dart';
import '../workout/group_picker_sheet.dart';
import 'motivation.dart';
import 'suggestions.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  Future<void> _startWorkout(BuildContext context, WidgetRef ref) async {
    final exercises = ref.read(userExercisesProvider).value ?? const [];
    final counts = <String, int>{};
    for (final exercise in exercises) {
      final category = exercise.exercise.category;
      counts[category] = (counts[category] ?? 0) + 1;
    }

    final groups = await showGroupPicker(
      context,
      exerciseCountByCategory: counts,
    );
    if (groups == null || groups.isEmpty || !context.mounted) return;

    ref.read(activeWorkoutProvider.notifier).start(groups);
    context.go('/workout');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final profile = ref.watch(profileProvider).value;
    final historyAsync = ref.watch(workoutHistoryProvider);
    final exercisesAsync = ref.watch(userExercisesProvider);
    final history = historyAsync.value ?? const <WorkoutSession>[];
    final exercises = exercisesAsync.value ?? const <UserExercise>[];
    final summary = ref.watch(achievementSummaryProvider);

    final displayName =
        profile?.username.trim().isNotEmpty == true
            ? profile!.username
            : (ref.watch(currentUserProvider)?.email?.split('@').first ??
                'Atleta');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            UserAvatar(
              imageUrl: profile?.avatarUrl ?? '',
              name: displayName,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Nível ${summary.level} · ${summary.xp} XP',
                    style: TextStyle(fontSize: 12, color: colors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Conquistas',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () => context.push('/achievements'),
          ),
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(workoutHistoryProvider);
          ref.invalidate(userExercisesProvider);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _MotivationBanner(
              profile: profile,
              history: history,
              exercises: exercises,
            ),
            const SizedBox(height: 16),
            _StartWorkoutCard(onStart: () => _startWorkout(context, ref)),
            const SizedBox(height: 20),
            _StatsGrid(history: history, exerciseCount: exercises.length),
            if (history.isNotEmpty) ...[
              const SizedBox(height: 20),
              _LastWorkoutCard(workout: history.first),
            ],
            const SizedBox(height: 24),
            _SuggestionsSection(
              onStartWorkout: () => _startWorkout(context, ref),
            ),
            const SizedBox(height: 4),
            const _ChallengesSection(),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Treinos recentes',
              actionLabel: history.length > 3 ? 'Ver todos' : null,
              onAction: () => context.go('/profile'),
            ),
            if (historyAsync.isLoading && history.isEmpty)
              const _LoadingCard()
            else if (history.isEmpty)
              EmptyState(
                icon: Icons.event_busy,
                message: 'Nenhum treino registrado ainda',
                actionLabel: 'Começar o primeiro',
                onAction: () => _startWorkout(context, ref),
              )
            else
              ...history
                  .take(3)
                  .map(
                    (workout) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WorkoutHistoryTile(workout: workout),
                    ),
                  ),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Exercícios recentes',
              actionLabel: 'Ver todos',
              onAction: () => context.go('/exercises'),
            ),
            if (exercisesAsync.isLoading && exercises.isEmpty)
              const _LoadingCard()
            else if (exercises.isEmpty)
              EmptyState(
                icon: Icons.fitness_center,
                message: 'Nenhum exercício cadastrado',
                actionLabel: 'Adicionar exercício',
                onAction: () => context.go('/exercises'),
              )
            else
              ..._recentExercises(exercises).map(
                (exercise) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ExerciseCard(
                    userExercise: exercise,
                    onTap: () => context.push('/exercises/${exercise.id}'),
                  ),
                ),
              ),
            if (exercises.isNotEmpty) ...[
              const SizedBox(height: 14),
              SectionHeader(
                title: 'Maior progresso',
                actionLabel: 'Ver todos',
                onAction: () => context.go('/exercises'),
              ),
              ..._topProgress(exercises).map(
                (exercise) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ProgressHighlightTile(userExercise: exercise),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Exercicios tocados mais recentemente.
  ///
  /// O React ordenava por `updated_at` / `progress_level`, campos que os
  /// documentos gravados pelo app nao tinham — a ordenacao caia em `NaN` e
  /// a lista saia praticamente aleatoria.
  List<UserExercise> _recentExercises(List<UserExercise> exercises) {
    final sorted = [...exercises]..sort((a, b) {
      final da = a.updatedAt ?? a.createdAt;
      final db = b.updatedAt ?? b.createdAt;
      if (da != null && db != null && da != db) return db.compareTo(da);
      if (da == null && db != null) return 1;
      if (da != null && db == null) return -1;
      return b.completedWorkouts.compareTo(a.completedWorkouts);
    });
    return sorted.take(3).toList();
  }

  List<UserExercise> _topProgress(List<UserExercise> exercises) {
    final sorted = [...exercises]..sort((a, b) {
      if (a.progressLevel != b.progressLevel) {
        return b.progressLevel.compareTo(a.progressLevel);
      }
      return b.completedWorkouts.compareTo(a.completedWorkouts);
    });
    return sorted.take(3).toList();
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}

class _MotivationBanner extends StatelessWidget {
  const _MotivationBanner({
    required this.profile,
    required this.history,
    required this.exercises,
  });

  final UserProfile? profile;
  final List<WorkoutSession> history;
  final List<UserExercise> exercises;

  @override
  Widget build(BuildContext context) {
    final message = buildMotivationalMessage(
      profile: profile,
      history: history,
      exercises: exercises,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: message.color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: message.color, width: 4)),
      ),
      child: Row(
        children: [
          Icon(message.icon, color: message.color, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              message.text,
              style: const TextStyle(fontSize: 14, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartWorkoutCard extends ConsumerWidget {
  const _StartWorkoutCard({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final active = ref.watch(activeWorkoutProvider);

    if (active != null) {
      return AppCard(
        onTap: () => context.go('/workout'),
        gradient: LinearGradient(
          colors: [colors.accent, colors.accent.withValues(alpha: 0.75)],
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(Icons.timer, color: Colors.white, size: 36),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Treino em andamento',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${Fmt.timer(active.elapsedSeconds)} · '
                    '${active.completedSets}/${active.totalSets} séries',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward, color: Colors.white),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.accent, colors.accent.withValues(alpha: 0.7)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.fitness_center, size: 52, color: Colors.white),
          const SizedBox(height: 12),
          const Text(
            'Pronto para treinar?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: colors.accent,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow),
              label: const Text(
                'Iniciar treino',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.history, required this.exerciseCount});

  final List<WorkoutSession> history;
  final int exerciseCount;

  @override
  Widget build(BuildContext context) {
    final streak = WorkoutStats.currentStreak(history);

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.3,
      children: [
        StatTile(
          icon: Icons.event_available,
          label: 'Treinos',
          value: '${history.length}',
          color: AppColors.primary,
        ),
        StatTile(
          icon: Icons.fitness_center,
          label: 'Exercícios',
          value: '$exerciseCount',
          color: AppColors.secondary,
        ),
        StatTile(
          icon: Icons.schedule,
          label: 'Tempo total',
          value: Fmt.duration(WorkoutStats.totalSeconds(history)),
          color: AppColors.orange,
        ),
        StatTile(
          icon: Icons.local_fire_department,
          label: 'Sequência',
          value: streak == 1 ? '1 dia' : '$streak dias',
          color: AppColors.success,
        ),
      ],
    );
  }
}

class _LastWorkoutCard extends StatelessWidget {
  const _LastWorkoutCard({required this.workout});

  final WorkoutSession workout;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AppCard(
      border: Border.all(color: colors.accent.withValues(alpha: 0.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.history, color: colors.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Último treino',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      Fmt.relativeDay(workout.startTime),
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  workout.category.isEmpty ? 'Treino' : workout.category,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MiniStat(
                      label: 'Duração',
                      value: Fmt.timer(workout.duration),
                    ),
                    _MiniStat(
                      label: 'Exercícios',
                      value: '${workout.exerciseCount}',
                    ),
                    _MiniStat(
                      label: 'Séries',
                      value: '${workout.completedSetCount}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: colors.textMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class _WorkoutHistoryTile extends StatelessWidget {
  const _WorkoutHistoryTile({required this.workout});

  final WorkoutSession workout;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.calendar_today, size: 18, color: colors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workout.category.isEmpty
                      ? 'Treino em ${Fmt.date(workout.startTime)}'
                      : workout.category,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.date(workout.startTime)} · '
                  '${Fmt.time(workout.startTime)} · '
                  '${Fmt.timer(workout.duration)} · '
                  '${workout.exerciseCount} exercícios',
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressHighlightTile extends StatelessWidget {
  const _ProgressHighlightTile({required this.userExercise});

  final UserExercise userExercise;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final almostThere = userExercise.completedWorkouts >= 8;

    return AppCard(
      onTap: () => context.push('/exercises/${userExercise.id}'),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ExerciseThumbnail(imageUrl: userExercise.exercise.imageUrl),
              Positioned(
                top: -6,
                right: -6,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${userExercise.progressLevel + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userExercise.exercise.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${userExercise.exercise.category} · '
                  '${userExercise.weightLabel}',
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Nível ${userExercise.progressLevel + 1}: '
                      '${userExercise.schemeLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondary,
                      ),
                    ),
                    Text(
                      '${userExercise.completedWorkouts}/$kWorkoutsPerLevel',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                AppProgressBar(value: userExercise.progressFraction, height: 6),
                if (almostThere) ...[
                  const SizedBox(height: 6),
                  Text(
                    '🔥 Próximo: ${userExercise.nextStepLabel}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionsSection extends ConsumerWidget {
  const _SuggestionsSection({required this.onStartWorkout});

  final VoidCallback onStartWorkout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = ref.watch(suggestionsProvider);
    if (suggestions.isEmpty) return const SizedBox.shrink();

    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Sugestões para você'),
        ...suggestions.map(
          (suggestion) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () {
                switch (suggestion.action) {
                  case SuggestionAction.startWorkout:
                    onStartWorkout();
                  case SuggestionAction.openExercises:
                    context.go('/exercises');
                  case SuggestionAction.openExercise:
                    if (suggestion.targetId != null) {
                      context.push('/exercises/${suggestion.targetId}');
                    }
                  case SuggestionAction.none:
                    context.go('/analytics');
                }
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: suggestion.color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      suggestion.icon,
                      size: 19,
                      color: suggestion.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          suggestion.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          suggestion.description,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: colors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${suggestion.actionLabel} →',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: suggestion.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

class _ChallengesSection extends ConsumerWidget {
  const _ChallengesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenges = ref.watch(challengesProvider);
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Desafios'),
        AppCard(
          child: Column(
            children: [
              for (var i = 0; i < challenges.length; i++) ...[
                if (i > 0) Divider(height: 22, color: colors.border),
                _ChallengeRow(challenge: challenges[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ChallengeRow extends StatelessWidget {
  const _ChallengeRow({required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: challenge.color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(challenge.icon, size: 18, color: challenge.color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      challenge.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (challenge.completed)
                    const Icon(
                      Icons.check_circle,
                      size: 18,
                      color: AppColors.success,
                    )
                  else
                    Text(
                      '+${challenge.reward} XP',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.textMuted,
                      ),
                    ),
                ],
              ),
              Text(
                challenge.description,
                style: TextStyle(fontSize: 12, color: colors.textMuted),
              ),
              const SizedBox(height: 6),
              AppProgressBar(
                value: challenge.fraction,
                height: 6,
                color:
                    challenge.completed ? AppColors.success : challenge.color,
              ),
              const SizedBox(height: 4),
              Text(
                '${challenge.current.toStringAsFixed(0)}'
                '/${challenge.target.toStringAsFixed(0)} · ${challenge.timeframe}',
                style: TextStyle(fontSize: 11, color: colors.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
