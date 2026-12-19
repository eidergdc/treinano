import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/workout.dart';

/// Cartao de um exercicio dentro do treino, com a grade de series.
/// Porta o `DraggableExerciseList.jsx`, incluindo o codigo de cores por
/// faixa de repeticoes (8 ambar, 10 azul, 12 esmeralda).
class WorkoutExerciseTile extends StatelessWidget {
  const WorkoutExerciseTile({
    super.key,
    required this.index,
    required this.workoutExercise,
    required this.isCurrent,
    required this.onToggleSet,
    required this.onSetCurrent,
    required this.onEdit,
    required this.onRemove,
    required this.onShowMedia,
  });

  final int index;
  final WorkoutExercise workoutExercise;
  final bool isCurrent;
  final void Function(int setIndex) onToggleSet;
  final VoidCallback onSetCurrent;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onShowMedia;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final exercise = workoutExercise.exercise;
    final reps = workoutExercise.reps;
    final repsColor = AppColors.forReps(reps, colors.accent);

    return AppCard(
      padding: const EdgeInsets.all(14),
      border:
          isCurrent
              ? Border.all(color: colors.accent, width: 2)
              : Border.all(color: Colors.transparent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap:
                    exercise.hasVideo || exercise.hasImage ? onShowMedia : null,
                child: ExerciseThumbnail(imageUrl: exercise.imageUrl, size: 68),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            exercise.name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isCurrent ? colors.accent : colors.text,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isCurrent)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'ATUAL',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: repsColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${workoutExercise.weight % 1 == 0 ? workoutExercise.weight.toStringAsFixed(0) : workoutExercise.weight.toStringAsFixed(1)} '
                            '${workoutExercise.weightUnit}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppChip(
                          label:
                              '${workoutExercise.totalSets}x${workoutExercise.reps}',
                          color: repsColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${workoutExercise.completedSets} de '
                            '${workoutExercise.totalSets} séries',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                        if (workoutExercise.isFullyCompleted)
                          const Text(
                            '✅ Concluído',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          )
                        else if (workoutExercise.isStarted)
                          const Text(
                            '⚠️ Incompleto',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.warning,
                            ),
                          )
                        else
                          Text(
                            'Não iniciado',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textMuted,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppProgressBar(
                      value:
                          workoutExercise.totalSets == 0
                              ? 0
                              : workoutExercise.completedSets /
                                  workoutExercise.totalSets,
                      height: 5,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Tres series por linha, medindo o espaco REAL disponivel.
          //
          // Antes a largura vinha de `MediaQuery.size.width` menos os
          // paddings escritos na mao, o que dava exatamente a largura
          // disponivel — folga zero. Qualquer arredondamento de ponto
          // flutuante empurrava a terceira serie para a linha de baixo,
          // que e o que aparecia na tela.
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              const perRow = 3;
              final width =
                  ((constraints.maxWidth - spacing * (perRow - 1)) / perRow)
                      .floorToDouble();

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (var i = 0; i < workoutExercise.sets.length; i++)
                    SizedBox(
                      width: width,
                      child: _SetButton(
                        index: i,
                        set: workoutExercise.sets[i],
                        isCurrent: isCurrent,
                        onTap: () => onToggleSet(i),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (!isCurrent)
                TextButton.icon(
                  onPressed: onSetCurrent,
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('Marcar como atual'),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Editar carga e séries',
                icon: const Icon(Icons.tune, size: 20),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Remover do treino',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onRemove,
              ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.drag_handle, color: colors.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SetButton extends StatelessWidget {
  const _SetButton({
    required this.index,
    required this.set,
    required this.isCurrent,
    required this.onTap,
  });

  final int index;
  final WorkoutSet set;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tint = AppColors.forReps(set.reps, colors.accent);

    final Color background;
    final Color foreground;
    if (set.completed) {
      background = tint;
      foreground = Colors.white;
    } else if (isCurrent) {
      background = tint.withValues(alpha: 0.18);
      foreground = tint;
    } else {
      background = colors.surface;
      foreground = colors.textMuted;
    }

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: set.completed || isCurrent ? tint : colors.border,
            ),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Série ${index + 1}',
                  maxLines: 1,
                  style: TextStyle(fontSize: 11, color: foreground),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${set.reps} reps',
                  maxLines: 1,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: foreground,
                  ),
                ),
              ),
              if (set.completed)
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.check, size: 14, color: Colors.white),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
