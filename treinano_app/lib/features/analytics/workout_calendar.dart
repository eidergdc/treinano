import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/workout.dart';

/// Calendario mensal com os dias treinados — porta o `WorkoutCalendar.jsx`.
class WorkoutCalendar extends StatefulWidget {
  const WorkoutCalendar({super.key, required this.history});

  final List<WorkoutSession> history;

  @override
  State<WorkoutCalendar> createState() => _WorkoutCalendarState();
}

class _WorkoutCalendarState extends State<WorkoutCalendar> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected;

  Map<DateTime, List<WorkoutSession>> get _byDay {
    final map = <DateTime, List<WorkoutSession>>{};
    for (final session in widget.history) {
      map.putIfAbsent(session.day, () => []).add(session);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final byDay = _byDay;

    final firstOfMonth = DateTime(_month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // `weekday` vai de 1 (segunda) a 7 (domingo); a grade comeca no domingo.
    final leadingBlanks = firstOfMonth.weekday % 7;

    final monthSessions =
        widget.history
            .where(
              (s) =>
                  s.startTime.year == _month.year &&
                  s.startTime.month == _month.month,
            )
            .toList();
    final trainedDaysInMonth = monthSessions.map((s) => s.day).toSet().length;

    final selectedSessions =
        _selected == null
            ? const <WorkoutSession>[]
            : (byDay[_selected] ?? const []);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed:
                        () => setState(() {
                          _month = DateTime(_month.year, _month.month - 1);
                          _selected = null;
                        }),
                  ),
                  Expanded(
                    child: Text(
                      Fmt.monthYear(_month),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed:
                        () => setState(() {
                          _month = DateTime(_month.year, _month.month + 1);
                          _selected = null;
                        }),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (final label in ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
                    Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1,
                ),
                itemCount: leadingBlanks + daysInMonth,
                itemBuilder: (context, index) {
                  if (index < leadingBlanks) return const SizedBox.shrink();

                  final day = index - leadingBlanks + 1;
                  final date = DateTime(_month.year, _month.month, day);
                  final sessions = byDay[date] ?? const [];
                  final hasWorkout = sessions.isNotEmpty;
                  final isToday = _isSameDay(date, DateTime.now());
                  final isSelected =
                      _selected != null && _isSameDay(date, _selected!);

                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap:
                        hasWorkout
                            ? () => setState(
                              () => _selected = isSelected ? null : date,
                            )
                            : null,
                    child: Container(
                      decoration: BoxDecoration(
                        color:
                            isSelected
                                ? colors.accent
                                : hasWorkout
                                ? colors.accent.withValues(alpha: 0.22)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border:
                            isToday
                                ? Border.all(color: colors.accent, width: 1.5)
                                : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  hasWorkout
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                              color:
                                  isSelected
                                      ? Colors.white
                                      : hasWorkout
                                      ? colors.accent
                                      : colors.textMuted,
                            ),
                          ),
                          if (sessions.length > 1)
                            Text(
                              '${sessions.length}×',
                              style: TextStyle(
                                fontSize: 9,
                                color:
                                    isSelected
                                        ? Colors.white70
                                        : colors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Icons.event_available,
                label: 'Treinos no mês',
                value: '${monthSessions.length}',
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                icon: Icons.today,
                label: 'Dias treinados',
                value: '$trainedDaysInMonth',
                color: AppColors.success,
              ),
            ),
          ],
        ),
        if (selectedSessions.isNotEmpty) ...[
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Fmt.date(_selected!),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 10),
                for (final session in selectedSessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.fitness_center,
                          size: 18,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                session.category.isEmpty
                                    ? 'Treino'
                                    : session.category,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                '${Fmt.time(session.startTime)} · '
                                '${Fmt.timer(session.duration)} · '
                                '${session.exerciseCount} exercícios',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
