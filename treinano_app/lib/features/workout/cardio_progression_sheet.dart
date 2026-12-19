import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/user_exercise.dart';
import 'cardio_editor.dart';

/// O que o usuário escolheu para a próxima fase da corrida.
class CardioProgressionChoice {
  const CardioProgressionChoice({
    required this.runSeconds,
    required this.walkSeconds,
    required this.level,
    required this.startsWithRun,
    required this.warmupSeconds,
    required this.warmupIsRun,
  });

  final int runSeconds;
  final int walkSeconds;
  final int level;

  /// Ordem das fases e aquecimento, que o editor de tempos pode mudar aqui
  /// mesmo — por isso voltam junto com a escolha.
  final bool startsWithRun;
  final int warmupSeconds;
  final bool warmupIsRun;
}

/// Mostrada quando uma corrida fecha os 10 treinos.
///
/// Mais enxuta que a de musculação de propósito: aqui só existe uma direção
/// de evolução (mais corrida, menos caminhada), então a escolha é aceitar o
/// próximo degrau ou ajustar os tempos na mão.
Future<CardioProgressionChoice?> showCardioProgressionSheet(
  BuildContext context, {
  required ProgressionOutcome outcome,
}) {
  return showModalBottomSheet<CardioProgressionChoice>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    useSafeArea: true,
    builder: (context) => _CardioProgressionSheet(outcome: outcome),
  );
}

class _CardioProgressionSheet extends StatefulWidget {
  const _CardioProgressionSheet({required this.outcome});

  final ProgressionOutcome outcome;

  @override
  State<_CardioProgressionSheet> createState() =>
      _CardioProgressionSheetState();
}

class _CardioProgressionSheetState extends State<_CardioProgressionSheet> {
  late final ConfettiController _confetti = ConfettiController(
    duration: const Duration(seconds: 2),
  )..play();

  UserExercise get _previous => widget.outcome.previous;
  UserExercise get _applied => widget.outcome.userExercise;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _ajustar() async {
    final r = await showCardioEditor(
      context,
      name: _previous.exercise.name,
      runSeconds: _applied.runSeconds,
      walkSeconds: _applied.walkSeconds,
      totalSeconds: _applied.totalSeconds,
      startsWithRun: _applied.startsWithRun,
      warmupSeconds: _applied.warmupSeconds,
      warmupIsRun: _applied.warmupIsRun,
    );
    if (r == null || !mounted) return;

    Navigator.of(context).pop(
      CardioProgressionChoice(
        runSeconds: r.runSeconds,
        walkSeconds: r.walkSeconds,
        level: _applied.progressLevel,
        startsWithRun: r.startsWithRun,
        warmupSeconds: r.warmupSeconds,
        warmupIsRun: r.warmupIsRun,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final meta = _applied.runsContinuously;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.directions_run, color: colors.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta ? 'Meta atingida! 🏆' : 'Evoluiu! 🎉',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '$kWorkoutsPerLevel sessões de '
                            '${_previous.exercise.name}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _Comparacao(anterior: _previous, aplicado: _applied),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    meta
                        ? '🏁 Agora é corrida contínua: '
                            '${Fmt.duration(_applied.totalSeconds)} sem parar. '
                            'Daqui pra frente, aumente a duração total quando '
                            'quiser um novo desafio.'
                        : '💡 A duração total continua em '
                            '${Fmt.duration(_applied.totalSeconds)} — o que '
                            'muda é quanto dela você passa correndo. Próximo '
                            'degrau: ${_applied.cardioNextStepLabel}.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: colors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _ajustar,
                        child: const Text('Ajustar tempos'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Combinado'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirectionality: BlastDirectionality.explosive,
          numberOfParticles: 24,
          gravity: 0.25,
          shouldLoop: false,
          colors: const [
            AppColors.primary,
            AppColors.secondary,
            AppColors.success,
            AppColors.warning,
          ],
        ),
      ],
    );
  }
}

class _Comparacao extends StatelessWidget {
  const _Comparacao({required this.anterior, required this.aplicado});

  final UserExercise anterior;
  final UserExercise aplicado;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Como estava',
                  style: TextStyle(fontSize: 11, color: colors.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  anterior.cardioSchemeLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward, color: colors.textMuted),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Agora',
                  style: TextStyle(fontSize: 11, color: colors.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  aplicado.cardioSchemeLabel,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
