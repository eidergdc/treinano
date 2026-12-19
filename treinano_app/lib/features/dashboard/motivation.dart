import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';
import '../stats/workout_stats.dart';

/// Mensagem de abertura do Dashboard, portada do `MotivationalMessage.jsx`.
///
/// A mensagem e estavel ao longo do dia (o indice vem do dia do ano), igual
/// ao original — ela nao muda a cada rebuild da tela.
@immutable
class MotivationalMessage {
  const MotivationalMessage({
    required this.text,
    required this.icon,
    required this.color,
  });

  final String text;
  final IconData icon;
  final Color color;
}

MotivationalMessage buildMotivationalMessage({
  required UserProfile? profile,
  required List<WorkoutSession> history,
  required List<UserExercise> exercises,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final name =
      (profile?.username.trim().isNotEmpty ?? false)
          ? profile!.username.split(' ').first
          : 'Atleta';

  final dayOfYear =
      reference.difference(DateTime(reference.year, 1, 1)).inDays + 1;
  final index = dayOfYear % 100;

  final hour = reference.hour;
  final greetings = switch (hour) {
    >= 5 && < 12 => ['Bom dia', 'Olá', 'E aí', 'Oi'],
    >= 12 && < 18 => ['Boa tarde', 'Olá', 'E aí', 'Oi'],
    >= 18 && < 22 => ['Boa noite', 'Olá', 'E aí', 'Oi'],
    _ => ['Olá', 'E aí', 'Oi', 'Salve'],
  };
  final greeting = greetings[index % greetings.length];

  final daysSince = WorkoutStats.daysSinceLastWorkout(history, now: reference);
  final streak = WorkoutStats.currentStreak(history, now: reference);
  final nearProgression = WorkoutStats.nearProgression(exercises).length;
  final isWeekend =
      reference.weekday == DateTime.saturday ||
      reference.weekday == DateTime.sunday;

  MotivationalMessage pick(List<String> options, IconData icon, Color color) {
    return MotivationalMessage(
      text: options[index % options.length],
      icon: icon,
      color: color,
    );
  }

  // Prioridade 1: parado ha uma semana ou mais.
  if (daysSince >= 7) {
    return pick(
      [
        '$greeting, $name! 😔 Sentimos sua falta! Que tal voltarmos aos treinos hoje?',
        '$greeting, $name! 💪 Já faz $daysSince dias... Seu corpo está esperando por você!',
        '$greeting, $name! 🔥 Hora de quebrar essa pausa e voltar mais forte!',
        '$greeting, $name! ⚡ Seus músculos estão com saudade do treino!',
      ],
      Icons.bolt,
      AppColors.danger,
    );
  }

  // Prioridade 2: exercicios perto de evoluir.
  if (nearProgression > 0) {
    return pick(
      [
        '$greeting, $name! 🎯 Você tem $nearProgression ${nearProgression == 1 ? 'exercício quase evoluindo' : 'exercícios quase evoluindo'}! Vamos lá!',
        '$greeting, $name! 🚀 Está quase na hora de aumentar o peso em alguns exercícios!',
        '$greeting, $name! 💪 Seus músculos estão prontos para o próximo nível!',
        '$greeting, $name! 🔥 A evolução está batendo na porta!',
      ],
      Icons.trending_up,
      AppColors.success,
    );
  }

  // Prioridade 3: sequencia longa.
  if (streak >= 7) {
    return pick(
      [
        '$greeting, $name! 🔥 $streak dias consecutivos! Você é imparável!',
        '$greeting, $name! 🏆 Que sequência incrível! Continue assim!',
        '$greeting, $name! ⚡ Sua dedicação é inspiradora!',
        '$greeting, $name! 💎 Você está brilhando com essa consistência!',
      ],
      Icons.emoji_events,
      AppColors.orange,
    );
  }

  // Prioridade 4: objetivo declarado no perfil.
  final goal = profile?.goal;
  if (goal != null && goal.isNotEmpty) {
    final byGoal = <String, List<String>>{
      'perder_peso': [
        '$greeting, $name! 🔥 Cada treino te aproxima do seu peso ideal!',
        '$greeting, $name! 💪 Queimando calorias e construindo força!',
        '$greeting, $name! ⚡ Seu corpo está se transformando a cada dia!',
      ],
      'ganhar_massa': [
        '$greeting, $name! 💪 Hora de construir músculos! Vamos crescer!',
        '$greeting, $name! 🏗️ Cada rep é um tijolo na construção do seu físico!',
        '$greeting, $name! 🚀 Seus músculos estão pedindo mais desafio!',
      ],
      'definir': [
        '$greeting, $name! ✨ Esculpindo o corpo dos seus sonhos!',
        '$greeting, $name! 🎯 Cada treino define mais sua silhueta!',
        '$greeting, $name! 💎 Lapidando seu físico como uma obra de arte!',
      ],
      'forca': [
        '$greeting, $name! 🏋️ Hora de mostrar sua força!',
        '$greeting, $name! ⚡ Você está ficando mais forte a cada dia!',
        '$greeting, $name! 💪 Quebre seus próprios recordes hoje!',
      ],
      'resistencia': [
        '$greeting, $name! 🏃 Sua resistência está melhorando!',
        '$greeting, $name! ⚡ Cada treino aumenta sua energia!',
        '$greeting, $name! 🔋 Você está carregando suas baterias!',
      ],
      'saude': [
        '$greeting, $name! ❤️ Investir na sua saúde é o melhor presente!',
        '$greeting, $name! 🌟 Seu corpo agradece cada movimento!',
        '$greeting, $name! 💚 Saúde em primeiro lugar!',
      ],
      'reabilitacao': [
        '$greeting, $name! 🌱 Um passo de cada vez, com constância!',
        '$greeting, $name! 💚 Respeite o seu ritmo — ele está evoluindo!',
      ],
    };
    return pick(
      byGoal[goal] ?? byGoal['saude']!,
      Icons.track_changes,
      AppColors.secondary,
    );
  }

  // Prioridade 5: fim de semana sem treino hoje.
  if (isWeekend && daysSince != 0) {
    return pick(
      [
        '$greeting, $name! 🎉 Fim de semana produtivo! Que tal um treino?',
        '$greeting, $name! 🌟 Fins de semana são perfeitos para focar em você!',
        '$greeting, $name! 💪 Weekend warrior mode ON!',
      ],
      Icons.wb_sunny,
      AppColors.warning,
    );
  }

  return pick(
    [
      '$greeting, $name! 💪 Hoje é um ótimo dia para treinar!',
      '$greeting, $name! 🔥 Sua jornada fitness continua!',
      '$greeting, $name! ⚡ Vamos fazer acontecer!',
      '$greeting, $name! 🎯 Cada treino te aproxima dos seus objetivos!',
      '$greeting, $name! 🌟 Você é mais forte do que imagina!',
      '$greeting, $name! 🚀 Hora de superar seus limites!',
      '$greeting, $name! 💎 Transforme suor em conquistas!',
      '$greeting, $name! 🏆 Disciplina vence motivação!',
      '$greeting, $name! ⚡ Sua energia positiva contagia!',
      '$greeting, $name! 🔥 Foco, força e fé!',
    ],
    Icons.star,
    AppColors.secondary,
  );
}
