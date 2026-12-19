import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../stats/workout_stats.dart';

/// O que uma conquista mede.
enum AchievementKind { workouts, streak, exercises, volume, hours, variety }

@immutable
class Achievement {
  const Achievement({
    required this.id,
    required this.name,
    required this.description,
    required this.kind,
    required this.target,
    required this.icon,
    required this.color,
    required this.xp,
  });

  final String id;
  final String name;
  final String description;
  final AchievementKind kind;
  final num target;
  final IconData icon;
  final Color color;
  final int xp;
}

/// Conquista com o progresso do usuario ja calculado.
@immutable
class AchievementProgress {
  const AchievementProgress({required this.achievement, required this.current});

  final Achievement achievement;
  final num current;

  bool get unlocked => current >= achievement.target;

  double get fraction =>
      (current / achievement.target).clamp(0.0, 1.0).toDouble();

  int get percent => (fraction * 100).round();
}

/// Catalogo fixo. Substitui as tabelas `achievements` do Supabase, que o app
/// React consultava com um id errado (`user.id` em vez de `user.uid`) e que
/// por isso nunca carregavam.
const List<Achievement> kAchievements = [
  // Treinos realizados
  Achievement(
    id: 'workouts-1',
    name: 'Primeiro Treino',
    description: 'Complete seu primeiro treino',
    kind: AchievementKind.workouts,
    target: 1,
    icon: Icons.play_circle_fill,
    color: AppColors.primary,
    xp: 50,
  ),
  Achievement(
    id: 'workouts-10',
    name: 'Pegando o Ritmo',
    description: 'Complete 10 treinos',
    kind: AchievementKind.workouts,
    target: 10,
    icon: Icons.fitness_center,
    color: AppColors.primary,
    xp: 100,
  ),
  Achievement(
    id: 'workouts-25',
    name: 'Frequentador',
    description: 'Complete 25 treinos',
    kind: AchievementKind.workouts,
    target: 25,
    icon: Icons.local_fire_department,
    color: AppColors.orange,
    xp: 200,
  ),
  Achievement(
    id: 'workouts-50',
    name: 'Veterano',
    description: 'Complete 50 treinos',
    kind: AchievementKind.workouts,
    target: 50,
    icon: Icons.military_tech,
    color: AppColors.warning,
    xp: 350,
  ),
  Achievement(
    id: 'workouts-100',
    name: 'Centurião',
    description: 'Complete 100 treinos',
    kind: AchievementKind.workouts,
    target: 100,
    icon: Icons.workspace_premium,
    color: AppColors.success,
    xp: 600,
  ),
  Achievement(
    id: 'workouts-200',
    name: 'Inabalável',
    description: 'Complete 200 treinos',
    kind: AchievementKind.workouts,
    target: 200,
    icon: Icons.emoji_events,
    color: AppColors.danger,
    xp: 1000,
  ),

  // Sequencia
  Achievement(
    id: 'streak-3',
    name: 'Três em Linha',
    description: 'Treine 3 dias seguidos',
    kind: AchievementKind.streak,
    target: 3,
    icon: Icons.bolt,
    color: AppColors.secondary,
    xp: 80,
  ),
  Achievement(
    id: 'streak-7',
    name: 'Semana Cheia',
    description: 'Treine 7 dias seguidos',
    kind: AchievementKind.streak,
    target: 7,
    icon: Icons.calendar_today,
    color: AppColors.secondary,
    xp: 180,
  ),
  Achievement(
    id: 'streak-14',
    name: 'Duas Semanas',
    description: 'Treine 14 dias seguidos',
    kind: AchievementKind.streak,
    target: 14,
    icon: Icons.event_available,
    color: AppColors.secondary,
    xp: 320,
  ),
  Achievement(
    id: 'streak-30',
    name: 'Mês Perfeito',
    description: 'Treine 30 dias seguidos',
    kind: AchievementKind.streak,
    target: 30,
    icon: Icons.whatshot,
    color: AppColors.danger,
    xp: 700,
  ),

  // Exercicios cadastrados
  Achievement(
    id: 'exercises-3',
    name: 'Montando a Rotina',
    description: 'Cadastre 3 exercícios',
    kind: AchievementKind.exercises,
    target: 3,
    icon: Icons.add_task,
    color: AppColors.success,
    xp: 40,
  ),
  Achievement(
    id: 'exercises-10',
    name: 'Arsenal Completo',
    description: 'Cadastre 10 exercícios',
    kind: AchievementKind.exercises,
    target: 10,
    icon: Icons.inventory_2,
    color: AppColors.success,
    xp: 120,
  ),
  Achievement(
    id: 'exercises-25',
    name: 'Biblioteca de Treino',
    description: 'Cadastre 25 exercícios',
    kind: AchievementKind.exercises,
    target: 25,
    icon: Icons.library_books,
    color: AppColors.success,
    xp: 260,
  ),

  // Volume total levantado
  Achievement(
    id: 'volume-10k',
    name: 'Dez Mil',
    description: 'Acumule 10.000 de volume total',
    kind: AchievementKind.volume,
    target: 10000,
    icon: Icons.scale,
    color: Color(0xFF6F42C1),
    xp: 150,
  ),
  Achievement(
    id: 'volume-100k',
    name: 'Cem Mil',
    description: 'Acumule 100.000 de volume total',
    kind: AchievementKind.volume,
    target: 100000,
    icon: Icons.trending_up,
    color: Color(0xFF6F42C1),
    xp: 450,
  ),
  Achievement(
    id: 'volume-500k',
    name: 'Meio Milhão',
    description: 'Acumule 500.000 de volume total',
    kind: AchievementKind.volume,
    target: 500000,
    icon: Icons.rocket_launch,
    color: Color(0xFF6F42C1),
    xp: 900,
  ),

  // Horas de treino
  Achievement(
    id: 'hours-10',
    name: '10 Horas',
    description: 'Acumule 10 horas de treino',
    kind: AchievementKind.hours,
    target: 10,
    icon: Icons.schedule,
    color: AppColors.orange,
    xp: 120,
  ),
  Achievement(
    id: 'hours-50',
    name: '50 Horas',
    description: 'Acumule 50 horas de treino',
    kind: AchievementKind.hours,
    target: 50,
    icon: Icons.hourglass_bottom,
    color: AppColors.orange,
    xp: 400,
  ),
  Achievement(
    id: 'hours-100',
    name: '100 Horas',
    description: 'Acumule 100 horas de treino',
    kind: AchievementKind.hours,
    target: 100,
    icon: Icons.timelapse,
    color: AppColors.orange,
    xp: 800,
  ),

  // Variedade de grupos musculares
  Achievement(
    id: 'variety-5',
    name: 'Corpo Equilibrado',
    description: 'Treine 5 grupos musculares diferentes',
    kind: AchievementKind.variety,
    target: 5,
    icon: Icons.donut_small,
    color: AppColors.repsIntermediate,
    xp: 100,
  ),
  Achievement(
    id: 'variety-9',
    name: 'Sem Dia de Perna Pulado',
    description: 'Treine 9 grupos musculares diferentes',
    kind: AchievementKind.variety,
    target: 9,
    icon: Icons.all_inclusive,
    color: AppColors.repsIntermediate,
    xp: 250,
  ),
  Achievement(
    id: 'variety-12',
    name: 'Explorador Completo',
    description: 'Treine todos os 12 grupos musculares',
    kind: AchievementKind.variety,
    target: 12,
    icon: Icons.star,
    color: AppColors.warning,
    xp: 500,
  ),
];

/// Resumo de gamificacao do usuario.
@immutable
class AchievementSummary {
  const AchievementSummary({
    required this.items,
    required this.xp,
    required this.level,
    required this.xpInLevel,
    required this.xpForNextLevel,
  });

  final List<AchievementProgress> items;
  final int xp;
  final int level;
  final int xpInLevel;
  final int xpForNextLevel;

  List<AchievementProgress> get unlocked =>
      items.where((i) => i.unlocked).toList();

  List<AchievementProgress> get locked =>
      items.where((i) => !i.unlocked).toList();

  /// A proxima conquista mais perto de ser desbloqueada.
  AchievementProgress? get nextUp {
    final pending =
        locked.where((i) => i.current > 0).toList()
          ..sort((a, b) => b.fraction.compareTo(a.fraction));
    return pending.isEmpty
        ? (locked.isEmpty ? null : locked.first)
        : pending.first;
  }

  double get levelProgress =>
      xpForNextLevel == 0 ? 1 : (xpInLevel / xpForNextLevel).clamp(0.0, 1.0);
}

/// XP necessario para sair de um nivel. Cresce 250 por nivel.
int xpToClearLevel(int level) => 500 + (level - 1) * 250;

AchievementSummary computeAchievements({
  required List<WorkoutSession> history,
  required List<UserExercise> exercises,
}) {
  final totalWorkouts = history.length;
  final streak = WorkoutStats.currentStreak(history);
  final bestStreak = WorkoutStats.longestStreak(history);
  final volume = history.fold<double>(0, (acc, w) => acc + w.totalVolume);
  final hours = WorkoutStats.totalSeconds(history) / 3600;
  final variety = WorkoutStats.muscleGroups(history).length;

  final items =
      kAchievements.map((achievement) {
        final current = switch (achievement.kind) {
          AchievementKind.workouts => totalWorkouts,
          // Usa a melhor sequencia ja alcancada: uma conquista nao deveria
          // ser "perdida" por voce ter tirado um dia de descanso.
          AchievementKind.streak => bestStreak > streak ? bestStreak : streak,
          AchievementKind.exercises => exercises.length,
          AchievementKind.volume => volume,
          AchievementKind.hours => hours,
          AchievementKind.variety => variety,
        };
        return AchievementProgress(achievement: achievement, current: current);
      }).toList();

  // XP = conquistas desbloqueadas + 25 por treino concluido.
  var xp = totalWorkouts * 25;
  for (final item in items) {
    if (item.unlocked) xp += item.achievement.xp;
  }

  var level = 1;
  var remaining = xp;
  while (remaining >= xpToClearLevel(level)) {
    remaining -= xpToClearLevel(level);
    level++;
  }

  return AchievementSummary(
    items: items,
    xp: xp,
    level: level,
    xpInLevel: remaining,
    xpForNextLevel: xpToClearLevel(level),
  );
}

final achievementSummaryProvider = Provider<AchievementSummary>((ref) {
  final history = ref.watch(workoutHistoryProvider).value ?? const [];
  final exercises = ref.watch(userExercisesProvider).value ?? const [];
  return computeAchievements(history: history, exercises: exercises);
});

// --------------------------------------------------------------------------
// Desafios (recorrentes)
// --------------------------------------------------------------------------

@immutable
class Challenge {
  const Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.target,
    required this.current,
    required this.timeframe,
    required this.reward,
    required this.icon,
    required this.color,
    this.endDate,
  });

  final String id;
  final String title;
  final String description;
  final num target;
  final num current;
  final String timeframe;
  final int reward;
  final IconData icon;
  final Color color;
  final DateTime? endDate;

  bool get completed => current >= target;

  double get fraction => (current / target).clamp(0.0, 1.0).toDouble();

  int get percent => (fraction * 100).round();
}

/// Os 5 desafios do `ChallengeSystem.jsx`, agora com as contas corretas.
List<Challenge> computeChallenges({
  required List<WorkoutSession> history,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final weekStart = WorkoutStats.startOfWeek(reference);
  final weekEnd = weekStart
      .add(const Duration(days: 7))
      .subtract(const Duration(milliseconds: 1));
  final week = WorkoutStats.inRange(history, weekStart, weekEnd);
  final month = WorkoutStats.thisMonth(history, now: reference);
  final endOfMonth = DateTime(reference.year, reference.month + 1, 0, 23, 59);

  return [
    Challenge(
      id: 'weekly-frequency',
      title: 'Frequência Semanal',
      description: 'Treine 4 vezes esta semana',
      target: 4,
      current: week.length,
      timeframe: 'semanal',
      reward: 100,
      icon: Icons.track_changes,
      color: AppColors.primary,
      endDate: weekEnd,
    ),
    Challenge(
      id: 'weekly-time',
      title: 'Tempo de Treino',
      description: 'Acumule 3 horas de treino esta semana',
      target: 180,
      current: WorkoutStats.totalSeconds(week) ~/ 60,
      timeframe: 'semanal',
      reward: 150,
      icon: Icons.schedule,
      color: AppColors.secondary,
      endDate: weekEnd,
    ),
    Challenge(
      id: 'muscle-variety',
      title: 'Variedade Muscular',
      description: 'Treine 5 grupos musculares diferentes',
      target: 5,
      current: WorkoutStats.muscleGroups(week).length,
      timeframe: 'semanal',
      reward: 120,
      icon: Icons.fitness_center,
      color: AppColors.success,
      endDate: weekEnd,
    ),
    Challenge(
      id: 'consistency',
      title: 'Consistência',
      description: 'Treine 3 dias consecutivos',
      target: 3,
      current: WorkoutStats.currentStreak(history, now: reference),
      timeframe: 'contínuo',
      reward: 200,
      icon: Icons.trending_up,
      color: const Color(0xFF6F42C1),
    ),
    Challenge(
      id: 'monthly-exercises',
      title: 'Explorador Mensal',
      description: 'Use 15 exercícios diferentes este mês',
      target: 15,
      current: WorkoutStats.exerciseNames(month).length,
      timeframe: 'mensal',
      reward: 300,
      icon: Icons.emoji_events,
      color: AppColors.orange,
      endDate: endOfMonth,
    ),
  ];
}

final challengesProvider = Provider<List<Challenge>>((ref) {
  final history = ref.watch(workoutHistoryProvider).value ?? const [];
  return computeChallenges(history: history);
});
