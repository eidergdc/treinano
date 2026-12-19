import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/workout.dart';
import 'cardio_session.dart';

/// Cartão de um exercício de corrida/caminhada dentro do treino.
///
/// Enquanto a sessão está rodando ele vira um cronômetro grande, legível de
/// relance com o celular no braço: a fase atual ocupa a tela toda do cartão
/// e muda de cor entre correr (laranja) e caminhar (azul).
class CardioExerciseTile extends StatelessWidget {
  const CardioExerciseTile({
    super.key,
    required this.index,
    required this.workoutExercise,
    required this.isCurrent,
    required this.session,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onEdit,
    required this.onRemove,
  });

  final int index;
  final WorkoutExercise workoutExercise;
  final bool isCurrent;

  /// A sessão em andamento, quando é deste exercício.
  final CardioSession? session;

  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  bool get _ativo => session != null;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final exercise = workoutExercise.exercise;

    return AppCard(
      padding: const EdgeInsets.all(14),
      border: Border.all(
        color: _ativo || isCurrent ? colors.accent : Colors.transparent,
        width: _ativo || isCurrent ? 2 : 1,
      ),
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
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const AppChip(label: 'Corrida', icon: Icons.directions_run),
            ],
          ),
          const SizedBox(height: 12),
          if (_ativo)
            _CronometroDeFase(session: session!)
          else
            _Plano(
              workoutExercise: workoutExercise,
              concluido: workoutExercise.cardioDoneSeconds,
            ),
          const SizedBox(height: 12),
          _Controles(
            ativo: _ativo,
            pausado: session?.isPaused ?? false,
            jaFez: workoutExercise.cardioDoneSeconds > 0,
            onStart: onStart,
            onPause: onPause,
            onResume: onResume,
            onStop: onStop,
            onEdit: onEdit,
            onRemove: onRemove,
          ),
        ],
      ),
    );
  }
}

/// O plano da sessão, antes de começar (ou depois de parar).
class _Plano extends StatelessWidget {
  const _Plano({required this.workoutExercise, required this.concluido});

  final WorkoutExercise workoutExercise;
  final int concluido;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final continua = workoutExercise.walkSeconds <= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              if (workoutExercise.warmupSeconds > 0)
                _Dado(
                  rotulo:
                      workoutExercise.warmupIsRun
                          ? 'Aquece correndo'
                          : 'Aquece andando',
                  valor: Fmt.timer(workoutExercise.warmupSeconds),
                  cor: AppColors.warning,
                ),
              _Dado(
                rotulo: 'Correndo',
                valor: Fmt.timer(workoutExercise.runSeconds),
                cor: AppColors.primary,
              ),
              if (!continua)
                _Dado(
                  rotulo: 'Caminhando',
                  valor: Fmt.timer(workoutExercise.walkSeconds),
                  cor: AppColors.secondary,
                ),
              _Dado(
                rotulo: 'Total',
                valor: Fmt.minutes(workoutExercise.totalSeconds),
                cor: colors.textMuted,
              ),
            ],
          ),
        ),
        if (concluido > 0) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                workoutExercise.isFullyCompleted
                    ? Icons.check_circle
                    : Icons.timelapse,
                size: 16,
                color:
                    workoutExercise.isFullyCompleted
                        ? AppColors.success
                        : AppColors.warning,
              ),
              const SizedBox(width: 8),
              Text(
                workoutExercise.isFullyCompleted
                    ? 'Concluído — ${Fmt.duration(concluido)}'
                    : 'Parcial — ${Fmt.duration(concluido)} de '
                        '${Fmt.duration(workoutExercise.totalSeconds)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color:
                      workoutExercise.isFullyCompleted
                          ? AppColors.success
                          : AppColors.warning,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado({required this.rotulo, required this.valor, required this.cor});

  final String rotulo;
  final String valor;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: TextStyle(fontSize: 11, color: colors.textMuted)),
          const SizedBox(height: 2),
          Text(
            valor,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: cor,
            ),
          ),
        ],
      ),
    );
  }
}

/// O cronômetro grande, com a fase atual.
class _CronometroDeFase extends StatelessWidget {
  const _CronometroDeFase({required this.session});

  final CardioSession session;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fase = session.phase();
    final correndo = fase == CardioPhase.running;
    final aquecendo = session.isWarmup();
    // O aquecimento tem cor propria para nao ser confundido, de relance,
    // com a caminhada de recuperacao entre as corridas.
    final cor =
        aquecendo
            ? AppColors.warning
            : (correndo ? AppColors.primary : AppColors.secondary);
    final restante = session.remainingInPhase();

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
          decoration: BoxDecoration(
            color: session.isPaused ? colors.surface : cor,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    correndo ? Icons.directions_run : Icons.directions_walk,
                    color: session.isPaused ? colors.textMuted : Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    session.isPaused
                        ? 'PAUSADO'
                        : aquecendo
                        ? 'AQUECENDO'
                        : (correndo ? 'CORRENDO' : 'CAMINHANDO'),
                    style: TextStyle(
                      color: session.isPaused ? colors.textMuted : Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                Fmt.timer(restante),
                style: TextStyle(
                  color: session.isPaused ? colors.text : Colors.white,
                  fontSize: 46,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: session.phaseProgress(),
                  minHeight: 5,
                  backgroundColor: Colors.white24,
                  valueColor: AlwaysStoppedAnimation(
                    session.isPaused ? colors.textMuted : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              aquecendo
                  ? (correndo ? 'Aquecimento correndo' : 'Aquecimento andando')
                  : 'Volta ${session.currentCycle()}',
              style: TextStyle(fontSize: 12, color: colors.textMuted),
            ),
            const Spacer(),
            Text(
              '${Fmt.timer(session.elapsed())} de '
              '${Fmt.timer(session.totalSeconds)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AppProgressBar(value: session.totalProgress(), height: 6),
      ],
    );
  }
}

class _Controles extends StatelessWidget {
  const _Controles({
    required this.ativo,
    required this.pausado,
    required this.jaFez,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onEdit,
    required this.onRemove,
  });

  final bool ativo;
  final bool pausado;
  final bool jaFez;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    if (ativo) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: pausado ? onResume : onPause,
              icon: Icon(pausado ? Icons.play_arrow : Icons.pause, size: 18),
              label: Text(pausado ? 'Retomar' : 'Pausar'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: onStop,
              icon: const Icon(Icons.stop, size: 18),
              label: const Text('Encerrar'),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: onStart,
            icon: const Icon(Icons.play_arrow, size: 18),
            label: Text(jaFez ? 'Correr de novo' : 'Começar'),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Editar tempos',
          icon: const Icon(Icons.tune, size: 20),
          onPressed: onEdit,
        ),
        IconButton(
          tooltip: 'Remover do treino',
          icon: const Icon(Icons.delete_outline, size: 20),
          onPressed: onRemove,
        ),
      ],
    );
  }
}
