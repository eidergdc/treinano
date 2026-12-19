import 'package:cloud_firestore/cloud_firestore.dart';

import 'exercise.dart';
import 'firestore_utils.dart';
import 'user_exercise.dart';

/// Uma serie dentro de um exercicio do treino.
class WorkoutSet {
  const WorkoutSet({
    required this.reps,
    required this.weight,
    this.completed = false,
  });

  final int reps;
  final double weight;
  final bool completed;

  WorkoutSet copyWith({int? reps, double? weight, bool? completed}) =>
      WorkoutSet(
        reps: reps ?? this.reps,
        weight: weight ?? this.weight,
        completed: completed ?? this.completed,
      );

  factory WorkoutSet.fromMap(Map<String, dynamic> data) => WorkoutSet(
    reps: Fs.integer(data, ['reps']) ?? 8,
    weight: Fs.number(data, ['weight', 'peso']) ?? 0,
    completed: Fs.boolean(data, ['completed', 'done']) ?? false,
  );

  Map<String, dynamic> toMap() => {
    'reps': reps,
    'weight': weight,
    'completed': completed,
  };
}

/// Um exercicio dentro do treino em andamento (ou do historico).
class WorkoutExercise {
  const WorkoutExercise({
    required this.id,
    required this.userExerciseId,
    required this.exercise,
    required this.sets,
    this.weightUnit = 'lbs',
    this.runSeconds = 0,
    this.walkSeconds = 0,
    this.totalSeconds = 0,
    this.startsWithRun = true,
    this.warmupSeconds = 0,
    this.warmupIsRun = false,
    this.cardioDoneSeconds = 0,
  });

  final String id;
  final String userExerciseId;
  final Exercise exercise;
  final List<WorkoutSet> sets;
  final String weightUnit;

  // ---- Corrida/caminhada ----
  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;

  /// Se o ciclo de intervalos abre correndo ou caminhando.
  final bool startsWithRun;

  /// Aquecimento no inicio, dentro de [totalSeconds].
  final int warmupSeconds;

  /// Se o aquecimento e correndo (o padrao e caminhando).
  final bool warmupIsRun;

  /// Segundos efetivamente percorridos nesta sessao.
  final int cardioDoneSeconds;

  bool get isCardio => exercise.isCardio;

  int get completedSets => sets.where((s) => s.completed).length;
  int get totalSets => sets.length;

  /// So conta para a progressao quem terminou.
  ///
  /// Na musculacao, todas as series marcadas. Na corrida, ter cumprido a
  /// duracao combinada (com 30s de tolerancia, porque ninguem para o
  /// cronometro no segundo exato).
  bool get isFullyCompleted {
    if (isCardio) {
      return totalSeconds > 0 && cardioDoneSeconds >= totalSeconds - 30;
    }
    return totalSets > 0 && completedSets == totalSets;
  }

  bool get isStarted => isCardio ? cardioDoneSeconds > 0 : completedSets > 0;

  double get weight => sets.isEmpty ? 0 : sets.first.weight;
  int get reps => sets.isEmpty ? 8 : sets.first.reps;

  /// Volume total (peso x reps das series concluidas).
  double get volume => sets
      .where((s) => s.completed)
      .fold(0.0, (acc, s) => acc + s.weight * s.reps);

  WorkoutExercise copyWith({
    List<WorkoutSet>? sets,
    String? weightUnit,
    int? runSeconds,
    int? walkSeconds,
    int? totalSeconds,
    bool? startsWithRun,
    int? warmupSeconds,
    bool? warmupIsRun,
    int? cardioDoneSeconds,
  }) => WorkoutExercise(
    id: id,
    userExerciseId: userExerciseId,
    exercise: exercise,
    sets: sets ?? this.sets,
    weightUnit: weightUnit ?? this.weightUnit,
    runSeconds: runSeconds ?? this.runSeconds,
    walkSeconds: walkSeconds ?? this.walkSeconds,
    totalSeconds: totalSeconds ?? this.totalSeconds,
    startsWithRun: startsWithRun ?? this.startsWithRun,
    warmupSeconds: warmupSeconds ?? this.warmupSeconds,
    warmupIsRun: warmupIsRun ?? this.warmupIsRun,
    cardioDoneSeconds: cardioDoneSeconds ?? this.cardioDoneSeconds,
  );

  factory WorkoutExercise.fromUserExercise(
    UserExercise userExercise, {
    required String id,
  }) {
    if (userExercise.isCardio) {
      return WorkoutExercise(
        id: id,
        userExerciseId: userExercise.id,
        exercise: userExercise.exercise,
        weightUnit: userExercise.weightUnit,
        sets: const [],
        runSeconds: userExercise.runSeconds,
        walkSeconds: userExercise.walkSeconds,
        totalSeconds: userExercise.totalSeconds,
        startsWithRun: userExercise.startsWithRun,
        warmupSeconds: userExercise.warmupSeconds,
        warmupIsRun: userExercise.warmupIsRun,
      );
    }

    return WorkoutExercise(
      id: id,
      userExerciseId: userExercise.id,
      exercise: userExercise.exercise,
      weightUnit: userExercise.weightUnit,
      sets: List.generate(
        userExercise.currentSets.clamp(1, 20),
        (_) => WorkoutSet(
          reps: userExercise.currentReps,
          weight: userExercise.currentWeight,
        ),
      ),
    );
  }

  /// Le o formato gravado pelo app React:
  /// `{ id, userExerciseId, exerciseData: { ..., exercise: {...} }, sets: [] }`
  factory WorkoutExercise.fromMap(Map<String, dynamic> data) {
    final exerciseData = Fs.map(data, ['exerciseData', 'exercise_data']) ?? {};
    final nested = Fs.map(exerciseData, ['exercise']) ?? exerciseData;
    final exerciseId =
        Fs.str(nested, ['id']) ??
        Fs.str(exerciseData, ['exerciseId', 'exercise_id']) ??
        '';

    return WorkoutExercise(
      id: Fs.str(data, ['id']) ?? exerciseId,
      userExerciseId:
          Fs.str(data, ['userExerciseId', 'user_exercise_id']) ??
          Fs.str(exerciseData, ['id']) ??
          '',
      exercise: Exercise.fromMap(exerciseId, nested),
      weightUnit: Fs.str(exerciseData, ['weightUnit', 'weight_unit']) ?? 'lbs',
      runSeconds:
          Fs.integer(exerciseData, ['runSeconds']) ??
          Fs.integer(data, ['runSeconds']) ??
          0,
      walkSeconds:
          Fs.integer(exerciseData, ['walkSeconds']) ??
          Fs.integer(data, ['walkSeconds']) ??
          0,
      totalSeconds:
          Fs.integer(exerciseData, ['totalSeconds']) ??
          Fs.integer(data, ['totalSeconds']) ??
          0,
      startsWithRun:
          Fs.boolean(exerciseData, ['startsWithRun']) ??
          Fs.boolean(data, ['startsWithRun']) ??
          true,
      warmupSeconds:
          Fs.integer(exerciseData, ['warmupSeconds']) ??
          Fs.integer(data, ['warmupSeconds']) ??
          0,
      warmupIsRun:
          Fs.boolean(exerciseData, ['warmupIsRun']) ??
          Fs.boolean(data, ['warmupIsRun']) ??
          false,
      cardioDoneSeconds: Fs.integer(data, ['cardioDoneSeconds']) ?? 0,
      sets: Fs.mapList(data, [
        'sets',
      ]).map(WorkoutSet.fromMap).toList(growable: false),
    );
  }

  Map<String, dynamic> toMap(UserExercise? source) => {
    'id': id,
    'userExerciseId': userExerciseId,
    if (isCardio) ...{
      'runSeconds': runSeconds,
      'walkSeconds': walkSeconds,
      'totalSeconds': totalSeconds,
      'startsWithRun': startsWithRun,
      'warmupSeconds': warmupSeconds,
      'warmupIsRun': warmupIsRun,
      'cardioDoneSeconds': cardioDoneSeconds,
    },
    'exerciseData':
        source?.toEmbeddedMap() ??
        {
          'id': userExerciseId,
          'weightUnit': weightUnit,
          'exercise': exercise.toEmbeddedMap(),
        },
    'sets': sets.map((s) => s.toMap()).toList(),
  };
}

/// Um treino salvo em `workout_history`.
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.userId,
    required this.startTime,
    required this.exercises,
    required this.category,
    this.endTime,
    this.duration = 0,
    this.notes = '',
  });

  final String id;
  final String userId;
  final DateTime startTime;
  final DateTime? endTime;

  /// Duracao em segundos (igual ao campo `duration` do React).
  final int duration;

  /// Grupos musculares, separados por virgula quando houver mais de um.
  final String category;
  final List<WorkoutExercise> exercises;
  final String notes;

  List<String> get categories =>
      category
          .split(',')
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .toList();

  int get exerciseCount => exercises.length;

  int get completedSetCount =>
      exercises.fold(0, (acc, e) => acc + e.completedSets);

  double get totalVolume => exercises.fold(0.0, (acc, e) => acc + e.volume);

  /// Data normalizada para meia-noite — usada em streak e calendario.
  DateTime get day => DateTime(startTime.year, startTime.month, startTime.day);

  factory WorkoutSession.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      WorkoutSession.fromMap(doc.id, doc.data() ?? const {});

  factory WorkoutSession.fromMap(String id, Map<String, dynamic> data) {
    final start =
        Fs.date(data, ['startTime', 'start_time', 'createdAt']) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return WorkoutSession(
      id: id,
      userId: Fs.str(data, ['userId', 'user_id']) ?? '',
      startTime: start,
      endTime: Fs.date(data, ['endTime', 'end_time']),
      duration: Fs.integer(data, ['duration']) ?? 0,
      category: Fs.str(data, ['category', 'categoria']) ?? '',
      notes: Fs.str(data, ['notes', 'observacoes']) ?? '',
      exercises: Fs.mapList(data, [
        'exercises',
      ]).map(WorkoutExercise.fromMap).toList(growable: false),
    );
  }

  Map<String, dynamic> toMap(Map<String, UserExercise> sources) => {
    'userId': userId,
    'startTime': Timestamp.fromDate(startTime),
    'endTime': Timestamp.fromDate(endTime ?? DateTime.now()),
    'duration': duration,
    'category': category,
    if (notes.isNotEmpty) 'notes': notes,
    'exercises':
        exercises.map((e) => e.toMap(sources[e.userExerciseId])).toList(),
    'createdAt': FieldValue.serverTimestamp(),
  };
}
