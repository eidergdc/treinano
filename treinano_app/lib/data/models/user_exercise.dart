import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/formatters.dart';
import 'exercise.dart';
import 'firestore_utils.dart';

/// Quantos treinos completos sao necessarios para evoluir de nivel.
const int kWorkoutsPerLevel = 10;

/// Quanto a corrida ganha (e a caminhada perde) a cada evolucao.
const int kCardioStepSeconds = 30;

/// Padroes de uma corrida nova: 3 min correndo, 2 min andando, 30 min no
/// total.
const int kCardioDefaultRun = 180;
const int kCardioDefaultWalk = 120;
const int kCardioDefaultTotal = 1800;

/// Passo do seletor de aquecimento, em segundos.
const int kCardioWarmupStep = 60;

/// Documento da colecao `user_exercises` — o progresso de UM usuario em UM
/// exercicio: carga atual, series, repeticoes, nivel e contador de treinos.
///
/// Este e o modelo onde o app React se perdia: `createCustomExercise`
/// gravava `current_weight` / `progress_level` / `completed_workouts`, mas
/// `updateExerciseProgress` lia `currentWeight` / `progressLevel` /
/// `completedWorkouts`. Aqui a leitura aceita as duas grafias.
class UserExercise {
  const UserExercise({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.exercise,
    this.currentWeight = 0,
    this.startingWeight = 0,
    this.currentSets = 3,
    this.currentReps = 8,
    this.progressLevel = 0,
    this.completedWorkouts = 0,
    this.weightUnit = 'lbs',
    this.runSeconds = kCardioDefaultRun,
    this.walkSeconds = kCardioDefaultWalk,
    this.totalSeconds = kCardioDefaultTotal,
    this.startsWithRun = true,
    this.warmupSeconds = 0,
    this.warmupIsRun = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String exerciseId;
  final Exercise exercise;

  final double currentWeight;
  final double startingWeight;
  final int currentSets;
  final int currentReps;

  /// 0 = 8 reps, 1 = 10 reps, 2 = 12 reps. Apos o nivel 2 a carga sobe e o
  /// ciclo recomeca no nivel 0.
  final int progressLevel;
  final int completedWorkouts;

  /// `kg` ou `lbs`.
  final String weightUnit;

  // ---- Campos de corrida/caminhada (usados quando o exercicio e cardio) --

  /// Segundos correndo em cada ciclo.
  final int runSeconds;

  /// Segundos caminhando em cada ciclo. Chega a zero quando a pessoa passa
  /// a correr direto.
  final int walkSeconds;

  /// Duracao total da sessao. Fica fixa; o que evolui e a proporcao
  /// correndo dentro dela.
  final int totalSeconds;

  /// Se o ciclo abre correndo (padrao) ou caminhando.
  final bool startsWithRun;

  /// Aquecimento antes do primeiro intervalo. Faz parte de
  /// [totalSeconds] — nao estende a sessao, apenas reserva o comeco dela.
  /// Zero significa comecar direto nos intervalos.
  final int warmupSeconds;

  /// Se o aquecimento e correndo. O padrao e caminhando, que e como a
  /// maioria aquece.
  final bool warmupIsRun;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isCardio => exercise.isCardio;

  /// Um ciclo completo (correr + andar).
  int get cycleSeconds => runSeconds + (walkSeconds > 0 ? walkSeconds : 0);

  bool get hasWarmup => warmupSeconds > 0;

  /// O que sobra da sessao para os intervalos, depois do aquecimento.
  int get intervalSeconds {
    final resta = totalSeconds - warmupSeconds;
    return resta < 0 ? 0 : resta;
  }

  /// Quantos ciclos cabem no tempo de intervalos.
  int get cycleCount =>
      cycleSeconds <= 0 ? 0 : (intervalSeconds / cycleSeconds).ceil();

  /// `true` quando nao ha mais caminhada: a meta foi atingida.
  bool get runsContinuously => walkSeconds <= 0;

  /// `3 min correndo · 2 min andando` ou `corrida contínua`.
  String get cardioSchemeLabel {
    if (runsContinuously) return 'corrida contínua';
    return startsWithRun
        ? '${_mmss(runSeconds)} correndo · ${_mmss(walkSeconds)} andando'
        : '${_mmss(walkSeconds)} andando · ${_mmss(runSeconds)} correndo';
  }

  String get cardioTotalLabel => Fmt.minutes(totalSeconds);

  /// `5min caminhando` — ou vazio quando nao ha aquecimento.
  String get cardioWarmupLabel {
    if (!hasWarmup) return '';
    return '${_mmss(warmupSeconds)} ${warmupIsRun ? 'correndo' : 'caminhando'}';
  }

  /// Quanto da sessao e corrida, de 0 a 1. O aquecimento entra na conta
  /// pelo que ele e: corrida se [warmupIsRun], caminhada caso contrario.
  double get runShare {
    if (totalSeconds <= 0) return 0;
    final correndoNoAquecimento = warmupIsRun ? warmupSeconds : 0;
    if (cycleSeconds <= 0) {
      return (correndoNoAquecimento / totalSeconds).clamp(0.0, 1.0);
    }
    final correndoNosIntervalos = intervalSeconds * (runSeconds / cycleSeconds);
    return ((correndoNoAquecimento + correndoNosIntervalos) / totalSeconds)
        .clamp(0.0, 1.0);
  }

  static String _mmss(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (s == 0) return '${m}min';
    if (m == 0) return '${s}s';
    return '${m}min${s.toString().padLeft(2, '0')}';
  }

  /// Incremento de carga ao fechar o ciclo dos 3 niveis.
  double get weightIncrement => weightUnit == 'kg' ? 2.5 : 5;

  double get progressFraction =>
      (completedWorkouts / kWorkoutsPerLevel).clamp(0.0, 1.0);

  int get progressPercent => (progressFraction * 100).round();

  /// `3x8`, `3x10`...
  String get schemeLabel => '${currentSets}x$currentReps';

  String get weightLabel {
    final rounded =
        currentWeight == currentWeight.roundToDouble()
            ? currentWeight.toStringAsFixed(0)
            : currentWeight.toStringAsFixed(1);
    return '$rounded $weightUnit';
  }

  /// O que acontece quando o contador chegar a 10.
  String get nextStepLabel {
    if (progressLevel >= 2) {
      final next = currentWeight + weightIncrement;
      final rounded =
          next == next.roundToDouble()
              ? next.toStringAsFixed(0)
              : next.toStringAsFixed(1);
      return '${currentSets}x8 ($rounded $weightUnit)';
    }
    return '${currentSets}x${repsForLevel(progressLevel + 1)}';
  }

  static int repsForLevel(int level) => switch (level) {
    1 => 10,
    2 => 12,
    _ => 8,
  };

  factory UserExercise.fromMap(
    String id,
    Map<String, dynamic> data, {
    required Exercise exercise,
  }) {
    return UserExercise(
      id: id,
      userId: Fs.str(data, ['userId', 'user_id']) ?? '',
      exerciseId: Fs.str(data, ['exerciseId', 'exercise_id']) ?? exercise.id,
      exercise: exercise,
      currentWeight: Fs.number(data, ['currentWeight', 'current_weight']) ?? 0,
      startingWeight:
          Fs.number(data, ['startingWeight', 'starting_weight']) ?? 0,
      currentSets: Fs.integer(data, ['currentSets', 'current_sets']) ?? 3,
      currentReps: Fs.integer(data, ['currentReps', 'current_reps']) ?? 8,
      progressLevel: Fs.integer(data, ['progressLevel', 'progress_level']) ?? 0,
      completedWorkouts:
          Fs.integer(data, ['completedWorkouts', 'completed_workouts']) ?? 0,
      weightUnit: Fs.str(data, ['weightUnit', 'weight_unit']) ?? 'lbs',
      runSeconds:
          Fs.integer(data, ['runSeconds', 'run_seconds']) ?? kCardioDefaultRun,
      walkSeconds:
          Fs.integer(data, ['walkSeconds', 'walk_seconds']) ??
          kCardioDefaultWalk,
      totalSeconds:
          Fs.integer(data, ['totalSeconds', 'total_seconds']) ??
          kCardioDefaultTotal,
      // Faltava ler estes dois: o editor gravava a ordem escolhida e a
      // leitura a descartava, entao toda corrida voltava comecando correndo.
      startsWithRun:
          Fs.boolean(data, ['startsWithRun', 'starts_with_run']) ?? true,
      warmupSeconds: Fs.integer(data, ['warmupSeconds', 'warmup_seconds']) ?? 0,
      warmupIsRun: Fs.boolean(data, ['warmupIsRun', 'warmup_is_run']) ?? false,
      createdAt: Fs.date(data, ['createdAt', 'created_at']),
      updatedAt: Fs.date(data, ['updatedAt', 'updated_at']),
    );
  }

  /// Escrita canonica. Tambem apaga as chaves `snake_case` legadas, para que
  /// o documento deixe de ter dois conjuntos de valores concorrentes.
  Map<String, dynamic> toProgressMap() => {
    'currentWeight': currentWeight,
    'currentSets': currentSets,
    'currentReps': currentReps,
    'progressLevel': progressLevel,
    'completedWorkouts': completedWorkouts,
    'weightUnit': weightUnit,
    'runSeconds': runSeconds,
    'walkSeconds': walkSeconds,
    'totalSeconds': totalSeconds,
    'startsWithRun': startsWithRun,
    'warmupSeconds': warmupSeconds,
    'warmupIsRun': warmupIsRun,
    'updatedAt': FieldValue.serverTimestamp(),
    'current_weight': FieldValue.delete(),
    'current_sets': FieldValue.delete(),
    'current_reps': FieldValue.delete(),
    'progress_level': FieldValue.delete(),
    'completed_workouts': FieldValue.delete(),
    'weight_unit': FieldValue.delete(),
    'updated_at': FieldValue.delete(),
  };

  /// Snapshot gravado dentro de `workout_history.exercises[].exerciseData`,
  /// no mesmo formato que o app React lia.
  Map<String, dynamic> toEmbeddedMap() => {
    'id': id,
    'userExerciseId': id,
    'exerciseId': exerciseId,
    'currentWeight': currentWeight,
    'currentSets': currentSets,
    'currentReps': currentReps,
    'progressLevel': progressLevel,
    'completedWorkouts': completedWorkouts,
    'weightUnit': weightUnit,
    if (isCardio) ...{
      'runSeconds': runSeconds,
      'walkSeconds': walkSeconds,
      'totalSeconds': totalSeconds,
      'startsWithRun': startsWithRun,
      'warmupSeconds': warmupSeconds,
      'warmupIsRun': warmupIsRun,
    },
    'exercise': exercise.toEmbeddedMap(),
  };

  UserExercise copyWith({
    Exercise? exercise,
    double? currentWeight,
    double? startingWeight,
    int? currentSets,
    int? currentReps,
    int? progressLevel,
    int? completedWorkouts,
    String? weightUnit,
    int? runSeconds,
    int? walkSeconds,
    int? totalSeconds,
    bool? startsWithRun,
    int? warmupSeconds,
    bool? warmupIsRun,
    DateTime? updatedAt,
  }) {
    return UserExercise(
      id: id,
      userId: userId,
      exerciseId: exerciseId,
      exercise: exercise ?? this.exercise,
      currentWeight: currentWeight ?? this.currentWeight,
      startingWeight: startingWeight ?? this.startingWeight,
      currentSets: currentSets ?? this.currentSets,
      currentReps: currentReps ?? this.currentReps,
      progressLevel: progressLevel ?? this.progressLevel,
      completedWorkouts: completedWorkouts ?? this.completedWorkouts,
      weightUnit: weightUnit ?? this.weightUnit,
      runSeconds: runSeconds ?? this.runSeconds,
      walkSeconds: walkSeconds ?? this.walkSeconds,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      startsWithRun: startsWithRun ?? this.startsWithRun,
      warmupSeconds: warmupSeconds ?? this.warmupSeconds,
      warmupIsRun: warmupIsRun ?? this.warmupIsRun,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Aplica um treino concluido, exatamente como `updateExerciseProgress`
  /// fazia: soma 1 ao contador e, ao atingir 10, evolui de nivel — ou sobe a
  /// carga e reinicia o ciclo, se ja estava no nivel 2.
  ProgressionOutcome applyCompletedWorkout() {
    if (isCardio) return _applyCardioWorkout();

    var level = progressLevel;
    var completed = completedWorkouts + 1;
    var reps = currentReps;
    var weight = currentWeight;
    var leveledUp = false;

    if (completed >= kWorkoutsPerLevel) {
      leveledUp = true;
      if (level < 2) {
        level += 1;
        reps = repsForLevel(level);
      } else {
        weight += weightIncrement;
        level = 0;
        reps = 8;
      }
      completed = 0;
    }

    return ProgressionOutcome(
      userExercise: copyWith(
        currentWeight: weight,
        currentReps: reps,
        progressLevel: level,
        completedWorkouts: completed,
        updatedAt: DateTime.now(),
      ),
      reachedMilestone: leveledUp,
      previous: this,
    );
  }

  /// Evolucao da corrida: a cada 10 sessoes, 30 segundos migram da
  /// caminhada para a corrida.
  ///
  /// A duracao total da sessao NAO muda — o que evolui e quanto dela voce
  /// passa correndo. Ex.: 3min/2min -> 3min30/1min30 -> 4min/1min ->
  /// 4min30/30s -> corrida continua.
  ProgressionOutcome _applyCardioWorkout() {
    var completed = completedWorkouts + 1;
    var run = runSeconds;
    var walk = walkSeconds;
    var level = progressLevel;
    var leveledUp = false;

    if (completed >= kWorkoutsPerLevel) {
      completed = 0;
      // Chegando na corrida continua, nao ha mais o que migrar.
      if (walk > 0) {
        leveledUp = true;
        final step = walk < kCardioStepSeconds ? walk : kCardioStepSeconds;
        run += step;
        walk -= step;
        level += 1;
      }
    }

    return ProgressionOutcome(
      userExercise: copyWith(
        runSeconds: run,
        walkSeconds: walk,
        progressLevel: level,
        completedWorkouts: completed,
        updatedAt: DateTime.now(),
      ),
      reachedMilestone: leveledUp,
      previous: this,
    );
  }

  /// Como ficaria a corrida apos a proxima evolucao.
  String get cardioNextStepLabel {
    if (runsContinuously) return 'corrida contínua — meta atingida';
    final step =
        walkSeconds < kCardioStepSeconds ? walkSeconds : kCardioStepSeconds;
    return '${_mmss(runSeconds + step)} correndo · '
        '${_mmss(walkSeconds - step)} andando';
  }
}

/// Resultado de `applyCompletedWorkout`.
class ProgressionOutcome {
  const ProgressionOutcome({
    required this.userExercise,
    required this.reachedMilestone,
    required this.previous,
  });

  final UserExercise userExercise;

  /// `true` quando o exercicio fechou os 10 treinos neste treino — e o que
  /// dispara o modal de sugestao de progressao ao final.
  final bool reachedMilestone;

  /// Estado anterior, usado pelo modal para mostrar "de X para Y".
  final UserExercise previous;
}
