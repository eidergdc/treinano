import '../../data/models/user_exercise.dart';
import '../../data/models/workout.dart';

/// Calculos derivados do historico de treinos.
///
/// No React a mesma conta era refeita (com pequenas diferencas) dentro do
/// Dashboard, do Profile, do ChallengeSystem, do WeeklyReport e do
/// MotivationalMessage. Aqui existe uma implementacao so.
class WorkoutStats {
  const WorkoutStats._();

  static DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Dias distintos em que houve treino, do mais recente para o mais antigo.
  static List<DateTime> trainedDays(List<WorkoutSession> history) {
    final days = <DateTime>{for (final w in history) w.day}.toList();
    days.sort((a, b) => b.compareTo(a));
    return days;
  }

  /// Sequencia de dias consecutivos de treino.
  ///
  /// Diferenca em relacao ao React: la a sequencia so contava se voce tivesse
  /// treinado **hoje** — treinou ontem e ainda nao treinou hoje, virava zero
  /// na virada da meia-noite. Aqui a sequencia continua valendo ate o fim do
  /// dia seguinte, que e como todo app de habito se comporta.
  static int currentStreak(List<WorkoutSession> history, {DateTime? now}) {
    final days = trainedDays(history);
    if (days.isEmpty) return 0;

    final today = _startOfDay(now ?? DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));

    DateTime cursor;
    if (days.first == today) {
      cursor = today;
    } else if (days.first == yesterday) {
      cursor = yesterday;
    } else {
      return 0;
    }

    final set = days.toSet();
    var streak = 0;
    while (set.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Maior sequencia ja alcancada.
  static int longestStreak(List<WorkoutSession> history) {
    final days = trainedDays(history);
    if (days.isEmpty) return 0;

    var best = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      final expected = days[i - 1].subtract(const Duration(days: 1));
      if (days[i] == expected) {
        run++;
        if (run > best) best = run;
      } else {
        run = 1;
      }
    }
    return best;
  }

  static int totalSeconds(List<WorkoutSession> history) =>
      history.fold(0, (acc, w) => acc + w.duration);

  static int longestWorkoutSeconds(List<WorkoutSession> history) =>
      history.fold(0, (acc, w) => w.duration > acc ? w.duration : acc);

  static int averageSeconds(List<WorkoutSession> history) =>
      history.isEmpty ? 0 : totalSeconds(history) ~/ history.length;

  static int daysSinceLastWorkout(
    List<WorkoutSession> history, {
    DateTime? now,
  }) {
    if (history.isEmpty) return -1;
    final today = _startOfDay(now ?? DateTime.now());
    final last = trainedDays(history).first;
    return today.difference(last).inDays;
  }

  /// Primeiro dia da semana (domingo), como no `calculateWeekData`.
  static DateTime startOfWeek(DateTime reference, {int weekOffset = 0}) {
    final base = _startOfDay(reference);
    return base.subtract(Duration(days: base.weekday % 7 + weekOffset * 7));
  }

  static List<WorkoutSession> inRange(
    List<WorkoutSession> history,
    DateTime start,
    DateTime end,
  ) {
    return history
        .where((w) => !w.startTime.isBefore(start) && !w.startTime.isAfter(end))
        .toList();
  }

  static List<WorkoutSession> thisWeek(
    List<WorkoutSession> history, {
    DateTime? now,
    int weekOffset = 0,
  }) {
    final start = startOfWeek(now ?? DateTime.now(), weekOffset: weekOffset);
    final end = start
        .add(const Duration(days: 7))
        .subtract(const Duration(milliseconds: 1));
    return inRange(history, start, end);
  }

  static List<WorkoutSession> thisMonth(
    List<WorkoutSession> history, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    return history
        .where(
          (w) =>
              w.startTime.year == reference.year &&
              w.startTime.month == reference.month,
        )
        .toList();
  }

  /// Grupos musculares distintos num conjunto de treinos. Trata o caso do
  /// `category` com varios grupos separados por virgula.
  static Set<String> muscleGroups(List<WorkoutSession> sessions) {
    final groups = <String>{};
    for (final session in sessions) {
      groups.addAll(session.categories);
    }
    return groups;
  }

  /// Exercicios distintos usados num conjunto de treinos.
  static Set<String> exerciseNames(List<WorkoutSession> sessions) {
    final names = <String>{};
    for (final session in sessions) {
      for (final exercise in session.exercises) {
        if (exercise.exercise.name.isNotEmpty) {
          names.add(exercise.exercise.name);
        }
      }
    }
    return names;
  }

  /// Exercicio mais treinado no periodo.
  static ({String name, int count})? mostTrained(
    List<WorkoutSession> sessions,
  ) {
    final counts = <String, int>{};
    for (final session in sessions) {
      for (final exercise in session.exercises) {
        final name = exercise.exercise.name;
        if (name.isEmpty) continue;
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return null;

    final sorted =
        counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return (name: sorted.first.key, count: sorted.first.value);
  }

  /// Series concluidas de um exercicio especifico ao longo do tempo —
  /// alimenta o grafico de evolucao de carga.
  static List<({DateTime date, double weight, int reps})> exerciseProgress(
    List<WorkoutSession> history,
    String userExerciseId,
  ) {
    final points = <({DateTime date, double weight, int reps})>[];
    for (final session in history) {
      for (final exercise in session.exercises) {
        if (exercise.userExerciseId != userExerciseId) continue;
        final done = exercise.sets.where((s) => s.completed).toList();
        if (done.isEmpty) continue;
        final heaviest = done
            .map((s) => s.weight)
            .reduce((a, b) => a > b ? a : b);
        points.add((
          date: session.startTime,
          weight: heaviest,
          reps: done.first.reps,
        ));
      }
    }
    points.sort((a, b) => a.date.compareTo(b.date));
    return points;
  }

  /// Volume total (kg/lbs x reps) por treino, do mais antigo ao mais novo.
  static List<({DateTime date, double volume})> volumeOverTime(
    List<WorkoutSession> history, {
    int take = 12,
  }) {
    final sorted = [...history]
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final slice =
        sorted.length > take ? sorted.sublist(sorted.length - take) : sorted;
    return slice
        .map((w) => (date: w.startTime, volume: w.totalVolume))
        .toList();
  }

  /// Quantos exercicios estao a 2 treinos ou menos de evoluir.
  static List<UserExercise> nearProgression(List<UserExercise> exercises) {
    return exercises
        .where(
          (e) =>
              e.completedWorkouts >= kWorkoutsPerLevel - 2 &&
              e.completedWorkouts < kWorkoutsPerLevel,
        )
        .toList();
  }
}
