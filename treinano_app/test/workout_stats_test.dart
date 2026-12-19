import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/data/models/exercise.dart';
import 'package:treinano_app/data/models/workout.dart';
import 'package:treinano_app/features/stats/workout_stats.dart';

WorkoutSession _session(
  DateTime date, {
  int duration = 1800,
  String category = 'Peito',
  List<WorkoutExercise> exercises = const [],
}) {
  return WorkoutSession(
    id: date.toIso8601String(),
    userId: 'u1',
    startTime: date,
    duration: duration,
    category: category,
    exercises: exercises,
  );
}

WorkoutExercise _exercise({
  String name = 'Supino',
  double weight = 40,
  int reps = 8,
  int completed = 3,
  int total = 3,
}) {
  return WorkoutExercise(
    id: name,
    userExerciseId: name,
    exercise: Exercise(id: name, name: name, category: 'Peito'),
    sets: List.generate(
      total,
      (i) => WorkoutSet(reps: reps, weight: weight, completed: i < completed),
    ),
  );
}

void main() {
  final now = DateTime(2026, 3, 15, 10);
  DateTime daysAgo(int days) =>
      DateTime(2026, 3, 15).subtract(Duration(days: days));

  group('sequência de dias', () {
    test('conta dias consecutivos terminando hoje', () {
      final history = [
        _session(daysAgo(0)),
        _session(daysAgo(1)),
        _session(daysAgo(2)),
        _session(daysAgo(4)),
      ];

      expect(WorkoutStats.currentStreak(history, now: now), 3);
    });

    test('a sequência sobrevive ao dia seguinte sem treino', () {
      // No React treinar ontem e não ter treinado hoje zerava a sequência
      // assim que passava da meia-noite.
      final history = [_session(daysAgo(1)), _session(daysAgo(2))];

      expect(WorkoutStats.currentStreak(history, now: now), 2);
    });

    test('zera depois de dois dias sem treinar', () {
      final history = [_session(daysAgo(2)), _session(daysAgo(3))];

      expect(WorkoutStats.currentStreak(history, now: now), 0);
    });

    test('vários treinos no mesmo dia contam como um dia', () {
      final history = [
        _session(DateTime(2026, 3, 15, 7)),
        _session(DateTime(2026, 3, 15, 19)),
        _session(daysAgo(1)),
      ];

      expect(WorkoutStats.currentStreak(history, now: now), 2);
    });

    test('a melhor sequência olha o histórico inteiro', () {
      final history = [
        _session(daysAgo(0)),
        _session(daysAgo(10)),
        _session(daysAgo(11)),
        _session(daysAgo(12)),
        _session(daysAgo(13)),
      ];

      expect(WorkoutStats.longestStreak(history), 4);
    });

    test('histórico vazio não quebra', () {
      expect(WorkoutStats.currentStreak(const [], now: now), 0);
      expect(WorkoutStats.longestStreak(const []), 0);
      expect(WorkoutStats.daysSinceLastWorkout(const [], now: now), -1);
    });
  });

  group('agregações', () {
    test('soma de tempo e média', () {
      final history = [
        _session(daysAgo(0), duration: 1800),
        _session(daysAgo(1), duration: 3600),
      ];

      expect(WorkoutStats.totalSeconds(history), 5400);
      expect(WorkoutStats.averageSeconds(history), 2700);
      expect(WorkoutStats.longestWorkoutSeconds(history), 3600);
    });

    test('separa grupos musculares de uma categoria composta', () {
      final history = [
        _session(daysAgo(0), category: 'Peito, Ombros, Tríceps'),
        _session(daysAgo(1), category: 'Costas'),
      ];

      expect(WorkoutStats.muscleGroups(history), {
        'Peito',
        'Ombros',
        'Tríceps',
        'Costas',
      });
    });

    test('volume soma apenas as séries concluídas', () {
      final session = _session(
        daysAgo(0),
        exercises: [_exercise(weight: 50, reps: 10, completed: 2, total: 3)],
      );

      expect(session.totalVolume, 1000);
      expect(session.completedSetCount, 2);
    });

    test('exercício mais treinado na semana', () {
      final history = [
        _session(daysAgo(0), exercises: [_exercise(name: 'Supino')]),
        _session(daysAgo(1), exercises: [_exercise(name: 'Supino')]),
        _session(daysAgo(2), exercises: [_exercise(name: 'Crucifixo')]),
      ];

      final top = WorkoutStats.mostTrained(history);
      expect(top?.name, 'Supino');
      expect(top?.count, 2);
    });
  });

  group('semana', () {
    test('a semana começa no domingo', () {
      // 15/03/2026 é um domingo.
      final start = WorkoutStats.startOfWeek(now);
      expect(start, DateTime(2026, 3, 15));
      expect(start.weekday, DateTime.sunday);
    });

    test('filtra os treinos da semana corrente', () {
      final history = [
        _session(DateTime(2026, 3, 15, 8)),
        _session(DateTime(2026, 3, 18, 8)),
        _session(DateTime(2026, 3, 14, 8)), // semana anterior
      ];

      expect(WorkoutStats.thisWeek(history, now: now).length, 2);
    });
  });
}
