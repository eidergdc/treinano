import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../services/feedback_service.dart';
import '../workout/active_workout_controller.dart';

/// Casca com a navegacao inferior. No app React isso era um header fixo com
/// sete links; numa barra nativa cabem cinco destinos confortavelmente, e
/// Conquistas/Configuracoes ficam acessiveis pelo topo de cada tela.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _destinations = [
    (
      path: '/dashboard',
      icon: Icons.home_outlined,
      active: Icons.home,
      label: 'Início',
    ),
    (
      path: '/exercises',
      icon: Icons.fitness_center_outlined,
      active: Icons.fitness_center,
      label: 'Exercícios',
    ),
    (
      path: '/workout',
      icon: Icons.play_circle_outline,
      active: Icons.play_circle_fill,
      label: 'Treinar',
    ),
    (
      path: '/analytics',
      icon: Icons.insights_outlined,
      active: Icons.insights,
      label: 'Progresso',
    ),
    (
      path: '/profile',
      icon: Icons.person_outline,
      active: Icons.person,
      label: 'Perfil',
    ),
  ];

  int get _currentIndex {
    final index = _destinations.indexWhere((d) => location.startsWith(d.path));
    return index < 0 ? 0 : index;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(activeWorkoutProvider);
    final showBanner = workout != null && !location.startsWith('/workout');

    return Scaffold(
      body: Column(
        children: [
          Expanded(child: child),
          if (showBanner) _ActiveWorkoutBanner(workout: workout),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          FeedbackService.instance.tap();
          context.go(_destinations[index].path);
        },
        destinations: [
          for (var i = 0; i < _destinations.length; i++)
            NavigationDestination(
              icon: Icon(_destinations[i].icon),
              selectedIcon: Icon(_destinations[i].active),
              label: _destinations[i].label,
            ),
        ],
      ),
    );
  }
}

/// Faixa que aparece quando ha um treino em andamento e voce esta em outra
/// tela — toque para voltar ao treino.
class _ActiveWorkoutBanner extends StatelessWidget {
  const _ActiveWorkoutBanner({required this.workout});

  final ActiveWorkout workout;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rest = workout.rest;

    return Material(
      color: colors.accent,
      child: InkWell(
        onTap: () => context.go('/workout'),
        child: SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.timer, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        rest != null
                            ? 'Descanso · ${Fmt.timer(rest.remainingSeconds)}'
                            : 'Treino em andamento',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${Fmt.timer(workout.elapsedSeconds)} · '
                        '${workout.completedSets}/${workout.totalSets} séries',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
