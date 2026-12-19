import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/user_exercise.dart';

/// Cartao de exercicio com o progresso rumo aos 10 treinos — porta o
/// `ExerciseCard.jsx`.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    super.key,
    required this.userExercise,
    this.onTap,
    this.showProgress = true,
    this.trailing,
  });

  final UserExercise userExercise;
  final VoidCallback? onTap;
  final bool showProgress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final exercise = userExercise.exercise;
    final repsColor = AppColors.forReps(
      userExercise.currentReps,
      colors.accent,
    );

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ExerciseThumbnail(imageUrl: exercise.imageUrl),
              if (exercise.hasVideo)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow,
                      size: 12,
                      color: Colors.white,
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
                  exercise.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    AppChip(label: exercise.category, color: colors.textMuted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: AppChip(
                        label:
                            userExercise.isCardio
                                ? userExercise.cardioSchemeLabel
                                : userExercise.schemeLabel,
                        color:
                            userExercise.isCardio
                                ? AppColors.secondary
                                : repsColor,
                        icon:
                            userExercise.isCardio ? Icons.directions_run : null,
                      ),
                    ),
                  ],
                ),
                if (showProgress) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        userExercise.isCardio
                            ? userExercise.cardioTotalLabel
                            : userExercise.weightLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                      Text(
                        '${userExercise.completedWorkouts}/$kWorkoutsPerLevel treinos',
                        style: TextStyle(fontSize: 12, color: colors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppProgressBar(
                    value: userExercise.progressFraction,
                    height: 6,
                  ),
                  if (userExercise.updatedAt != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Última atualização: '
                      '${Fmt.relativeDay(userExercise.updatedAt!)}',
                      style: TextStyle(fontSize: 11, color: colors.textMuted),
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ] else
            Icon(Icons.chevron_right, color: colors.textMuted),
        ],
      ),
    );
  }
}
