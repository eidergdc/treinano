import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../stats/workout_stats.dart';
import 'progress_chart.dart';
import 'workout_calendar.dart';

class AnalyticsPage extends ConsumerStatefulWidget {
  const AnalyticsPage({super.key});

  @override
  ConsumerState<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends ConsumerState<AnalyticsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(workoutHistoryProvider).value ?? const [];
    final exercises = ref.watch(userExercisesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progresso'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Visão geral'),
            Tab(text: 'Evolução'),
            Tab(text: 'Calendário'),
            Tab(text: 'Semana'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _OverviewTab(history: history, exercises: exercises),
          _ProgressTab(history: history, exercises: exercises),
          _CalendarTab(history: history),
          _WeekTab(history: history),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.history, required this.exercises});

  final List<WorkoutSession> history;
  final List<UserExercise> exercises;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (history.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: EmptyState(
          icon: Icons.insights,
          message: 'Faça seu primeiro treino para ver as estatísticas aqui.',
        ),
      );
    }

    final total = WorkoutStats.totalSeconds(history);
    final average = WorkoutStats.averageSeconds(history);
    final volumePoints = WorkoutStats.volumeOverTime(history);
    final monthSessions = WorkoutStats.thisMonth(history);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            StatTile(
              icon: Icons.event_available,
              label: 'Total de treinos',
              value: '${history.length}',
              color: AppColors.primary,
            ),
            StatTile(
              icon: Icons.fitness_center,
              label: 'Exercícios',
              value: '${exercises.length}',
              color: AppColors.secondary,
            ),
            StatTile(
              icon: Icons.schedule,
              label: 'Tempo total',
              value: Fmt.duration(total),
              color: AppColors.orange,
            ),
            StatTile(
              icon: Icons.av_timer,
              label: 'Tempo médio',
              value: Fmt.duration(average),
              color: AppColors.success,
            ),
            StatTile(
              icon: Icons.local_fire_department,
              label: 'Sequência atual',
              value: '${WorkoutStats.currentStreak(history)} dias',
              color: AppColors.danger,
            ),
            StatTile(
              icon: Icons.emoji_events,
              label: 'Melhor sequência',
              value: '${WorkoutStats.longestStreak(history)} dias',
              color: AppColors.warning,
            ),
          ],
        ),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Volume por treino',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Text(
                'Soma de peso × repetições das séries concluídas',
                style: TextStyle(fontSize: 12, color: colors.textMuted),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 190,
                child: ProgressLineChart(
                  points: [
                    for (final point in volumePoints)
                      (x: point.date, y: point.volume),
                  ],
                ),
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
                'Resumo do mês',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _MonthStat(
                    label: 'Treinos',
                    value: '${monthSessions.length}',
                  ),
                  _MonthStat(
                    label: 'Grupos',
                    value: '${WorkoutStats.muscleGroups(monthSessions).length}',
                  ),
                  _MonthStat(
                    label: 'Tempo',
                    value: Fmt.duration(
                      WorkoutStats.totalSeconds(monthSessions),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _MuscleGroupBreakdown(history: history),
      ],
    );
  }
}

class _MonthStat extends StatelessWidget {
  const _MonthStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: colors.accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: colors.textMuted)),
        ],
      ),
    );
  }
}

/// Distribuicao de treinos por grupo muscular.
class _MuscleGroupBreakdown extends StatelessWidget {
  const _MuscleGroupBreakdown({required this.history});

  final List<WorkoutSession> history;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final counts = <String, int>{};
    for (final session in history) {
      for (final group in session.categories) {
        counts[group] = (counts[group] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return const SizedBox.shrink();

    final sorted =
        counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final max = sorted.first.value;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Grupos mais treinados',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 14),
          for (final entry in sorted.take(8))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 86,
                    child: Text(
                      entry.key,
                      style: const TextStyle(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: AppProgressBar(value: entry.value / max, height: 8),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${entry.value}',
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

class _ProgressTab extends StatefulWidget {
  const _ProgressTab({required this.history, required this.exercises});

  final List<WorkoutSession> history;
  final List<UserExercise> exercises;

  @override
  State<_ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<_ProgressTab> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (widget.exercises.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: EmptyState(
          icon: Icons.show_chart,
          message: 'Cadastre exercícios para acompanhar a evolução da carga.',
        ),
      );
    }

    final selected =
        _selectedId == null
            ? null
            : widget.exercises.where((e) => e.id == _selectedId).firstOrNull;

    final points =
        selected == null
            ? const <({DateTime date, double weight, int reps})>[]
            : WorkoutStats.exerciseProgress(widget.history, selected.id);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Escolha um exercício',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedId,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                hint: const Text('Selecione...'),
                items: [
                  for (final exercise in widget.exercises)
                    DropdownMenuItem(
                      value: exercise.id,
                      child: Text(
                        '${exercise.exercise.name} · '
                        '${exercise.exercise.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _selectedId = value),
              ),
            ],
          ),
        ),
        if (selected != null) ...[
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selected.exercise.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  'Carga atual: ${selected.weightLabel} · '
                  '${selected.schemeLabel} · nível ${selected.progressLevel + 1}',
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: ProgressLineChart(
                    points: [
                      for (final point in points)
                        (x: point.date, y: point.weight),
                    ],
                    unit: selected.weightUnit,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  points.length < 2
                      ? 'São necessários ao menos 2 treinos com este '
                          'exercício para montar o gráfico.'
                      : '${points.length} treinos registrados com este exercício.',
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CalendarTab extends StatelessWidget {
  const _CalendarTab({required this.history});

  final List<WorkoutSession> history;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: WorkoutCalendar(history: history),
    );
  }
}

class _WeekTab extends StatefulWidget {
  const _WeekTab({required this.history});

  final List<WorkoutSession> history;

  @override
  State<_WeekTab> createState() => _WeekTabState();
}

class _WeekTabState extends State<_WeekTab> {
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final start = WorkoutStats.startOfWeek(DateTime.now(), weekOffset: _offset);
    final end = start.add(const Duration(days: 6));
    final sessions = WorkoutStats.thisWeek(widget.history, weekOffset: _offset);

    final minutesPerDay = List.generate(7, (index) {
      final day = start.add(Duration(days: index));
      final ofDay = sessions.where(
        (s) =>
            s.startTime.year == day.year &&
            s.startTime.month == day.month &&
            s.startTime.day == day.day,
      );
      return ofDay.fold<int>(0, (acc, s) => acc + s.duration) ~/ 60;
    });

    final mostTrained = WorkoutStats.mostTrained(sessions);
    final groups = WorkoutStats.muscleGroups(sessions);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(() => _offset++),
            ),
            Expanded(
              child: Text(
                '${Fmt.dayMonth(start)} – ${Fmt.dayMonth(end)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: _offset == 0 ? null : () => setState(() => _offset--),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Minutos por dia',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 170,
                child: WeekBarChart(minutesPerDay: minutesPerDay),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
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
              value: '${sessions.length}',
              color: AppColors.primary,
            ),
            StatTile(
              icon: Icons.schedule,
              label: 'Tempo',
              value: Fmt.duration(WorkoutStats.totalSeconds(sessions)),
              color: AppColors.orange,
            ),
            StatTile(
              icon: Icons.category,
              label: 'Grupos',
              value: '${groups.length}',
              color: AppColors.success,
            ),
            StatTile(
              icon: Icons.repeat,
              label: 'Exercícios',
              value: '${sessions.fold<int>(0, (a, s) => a + s.exerciseCount)}',
              color: AppColors.secondary,
            ),
          ],
        ),
        if (mostTrained != null) ...[
          const SizedBox(height: 16),
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.star, color: AppColors.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Exercício mais treinado',
                        style: TextStyle(fontSize: 12, color: colors.textMuted),
                      ),
                      Text(
                        mostTrained.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${mostTrained.count}x',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (groups.isNotEmpty) ...[
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Grupos da semana',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final group in groups) AppChip(label: group)],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
