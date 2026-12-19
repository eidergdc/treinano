import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import 'active_workout_controller.dart';

/// Cronometro do treino (contando para cima) exibido no topo da tela.
class WorkoutClock extends StatelessWidget {
  const WorkoutClock({
    super.key,
    required this.elapsedSeconds,
    required this.completedSets,
    required this.totalSets,
  });

  final int elapsedSeconds;
  final int completedSets;
  final int totalSets;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: colors.accent, size: 26),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tempo de treino',
                style: TextStyle(fontSize: 11, color: colors.textMuted),
              ),
              Text(
                Fmt.timer(elapsedSeconds),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Séries',
                style: TextStyle(fontSize: 11, color: colors.textMuted),
              ),
              Text(
                '$completedSets/$totalSets',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Painel do descanso, com contagem regressiva, barra de progresso e
/// atalhos de +30s / pular. Fica vermelho nos ultimos 10 segundos e pulsa
/// nos ultimos 3 — o mesmo comportamento do `Timer.jsx`.
class RestTimerPanel extends StatefulWidget {
  const RestTimerPanel({
    super.key,
    required this.rest,
    required this.onAdd,
    required this.onSkip,
  });

  final RestTimer rest;
  final VoidCallback onAdd;
  final VoidCallback onSkip;

  @override
  State<RestTimerPanel> createState() => _RestTimerPanelState();
}

class _RestTimerPanelState extends State<RestTimerPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.rest.remainingSeconds;
    final isFinal = remaining <= 3;
    final isWarning = remaining <= 10;

    final background =
        isFinal
            ? AppColors.danger
            : isWarning
            ? AppColors.orange
            : AppColors.secondary;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final scale = isFinal ? 1 + _pulse.value * 0.03 : 1.0;
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: background.withValues(alpha: 0.45),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.hourglass_bottom, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.rest.isExerciseRest
                        ? 'Descanso entre exercícios'
                        : 'Descanso entre séries',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  Fmt.timer(remaining),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: 1 - widget.rest.progress,
                minHeight: 6,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white24,
                    ),
                    onPressed: widget.onAdd,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('30s'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: background,
                      backgroundColor: Colors.white,
                    ),
                    onPressed: widget.onSkip,
                    icon: const Icon(Icons.skip_next, size: 18),
                    label: const Text('Pular'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
