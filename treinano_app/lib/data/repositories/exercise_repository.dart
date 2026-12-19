import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/exercise.dart';
import '../models/user_exercise.dart';

/// Acesso as colecoes `exercises` e `user_exercises`.
class ExerciseRepository {
  ExerciseRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _exercises =>
      _db.collection('exercises');

  CollectionReference<Map<String, dynamic>> get _userExercises =>
      _db.collection('user_exercises');

  /// Lista reativa dos exercicios do usuario, ja com a definicao do
  /// exercicio embutida.
  ///
  /// O React fazia 1 + N leituras (um `getDoc` por exercicio, em serie).
  /// Aqui as definicoes sao buscadas em lotes de 30 via `whereIn`, o que em
  /// uma lista de 40 exercicios cai de 41 idas ao banco para 3.
  Stream<List<UserExercise>> watchUserExercises(String userId) {
    return _userExercises
        .where('userId', isEqualTo: userId)
        .snapshots()
        .asyncMap((snapshot) => _hydrate(snapshot.docs));
  }

  Future<List<UserExercise>> fetchUserExercises(String userId) async {
    final snapshot =
        await _userExercises.where('userId', isEqualTo: userId).get();
    return _hydrate(snapshot.docs);
  }

  Future<List<UserExercise>> _hydrate(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    if (docs.isEmpty) return const [];

    final exerciseIds = <String>{};
    for (final doc in docs) {
      final data = doc.data();
      final id = (data['exerciseId'] ?? data['exercise_id'])?.toString();
      if (id != null && id.isNotEmpty) exerciseIds.add(id);
    }

    final definitions = await _fetchExercises(exerciseIds);

    final result = <UserExercise>[];
    for (final doc in docs) {
      final data = doc.data();
      final exerciseId =
          (data['exerciseId'] ?? data['exercise_id'])?.toString() ?? '';
      final definition = definitions[exerciseId];
      // Exercicio base apagado: em vez de sumir com o registro (o React
      // descartava silenciosamente), mostramos um placeholder para o
      // usuario poder remover ou recriar.
      final exercise =
          definition ??
          Exercise(
            id: exerciseId,
            name: 'Exercício removido',
            category: 'Outro',
            description: 'A definição deste exercício não existe mais.',
          );
      result.add(UserExercise.fromMap(doc.id, data, exercise: exercise));
    }

    result.sort((a, b) {
      final da = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return result;
  }

  Future<Map<String, Exercise>> _fetchExercises(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    final list = ids.toList();
    final result = <String, Exercise>{};

    // `whereIn` aceita no maximo 30 valores por consulta.
    for (var i = 0; i < list.length; i += 30) {
      final chunk = list.sublist(i, (i + 30).clamp(0, list.length));
      final snapshot =
          await _exercises.where(FieldPath.documentId, whereIn: chunk).get();
      for (final doc in snapshot.docs) {
        result[doc.id] = Exercise.fromDoc(doc);
      }
    }
    return result;
  }

  Future<UserExercise?> fetchUserExercise(String userExerciseId) async {
    final doc = await _userExercises.doc(userExerciseId).get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    final exerciseId =
        (data['exerciseId'] ?? data['exercise_id'])?.toString() ?? '';
    final exerciseDoc = await _exercises.doc(exerciseId).get();
    if (!exerciseDoc.exists) return null;
    return UserExercise.fromMap(
      doc.id,
      data,
      exercise: Exercise.fromDoc(exerciseDoc),
    );
  }

  /// Cria a definicao do exercicio e o vinculo com o usuario numa unica
  /// escrita atomica (no React eram dois `addDoc` soltos: se o segundo
  /// falhasse, sobrava um exercicio orfao em `exercises`).
  Future<String> createCustomExercise({
    required String userId,
    required String name,
    required String category,
    String description = '',
    String imageUrl = '',
    String videoUrl = '',
    double initialWeight = 0,
    int sets = 3,
    int reps = 8,
    String weightUnit = 'lbs',
    ExerciseKind kind = ExerciseKind.strength,
    int runSeconds = kCardioDefaultRun,
    int walkSeconds = kCardioDefaultWalk,
    int totalSeconds = kCardioDefaultTotal,
    bool startsWithRun = true,
    int warmupSeconds = 0,
    bool warmupIsRun = false,
  }) async {
    final exerciseRef = _exercises.doc();
    final userExerciseRef = _userExercises.doc();

    final batch = _db.batch();
    batch.set(exerciseRef, {
      'name': name.trim(),
      'description': description.trim(),
      'category': category,
      'imageUrl': imageUrl,
      'videoUrl': videoUrl,
      'isCustom': true,
      'kind': kind.wire,
      'createdBy': userId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(userExerciseRef, {
      'userId': userId,
      'exerciseId': exerciseRef.id,
      'currentWeight': initialWeight,
      'startingWeight': initialWeight,
      'currentSets': sets,
      'currentReps': reps,
      'progressLevel': 0,
      'completedWorkouts': 0,
      'weightUnit': weightUnit,
      if (kind == ExerciseKind.cardio) ...{
        'runSeconds': runSeconds,
        'walkSeconds': walkSeconds,
        'totalSeconds': totalSeconds,
        'startsWithRun': startsWithRun,
        'warmupSeconds': warmupSeconds,
        'warmupIsRun': warmupIsRun,
      },
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    return userExerciseRef.id;
  }

  /// Atualiza o plano de uma corrida: tempos, ordem das fases e
  /// aquecimento.
  Future<void> updateCardioPlan(
    String userExerciseId, {
    required int runSeconds,
    required int walkSeconds,
    required int totalSeconds,
    required bool startsWithRun,
    required int warmupSeconds,
    required bool warmupIsRun,
  }) {
    return _userExercises.doc(userExerciseId).update({
      'runSeconds': runSeconds,
      'walkSeconds': walkSeconds,
      'totalSeconds': totalSeconds,
      'startsWithRun': startsWithRun,
      'warmupSeconds': warmupSeconds,
      'warmupIsRun': warmupIsRun,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Aplica a progressao escolhida numa corrida.
  ///
  /// [startsWithRun], [warmupSeconds] e [warmupIsRun] vem junto porque o
  /// modal de progressao permite abrir o editor de tempos, onde eles podem
  /// mudar — e nao gravar o que foi ajustado ali era justamente o bug de
  /// "salvei e ele apagou o que eu escolhi".
  Future<void> applyCardioProgression(
    String userExerciseId, {
    required int runSeconds,
    required int walkSeconds,
    required int level,
    required bool startsWithRun,
    required int warmupSeconds,
    required bool warmupIsRun,
  }) {
    return _userExercises.doc(userExerciseId).update({
      'runSeconds': runSeconds,
      'walkSeconds': walkSeconds,
      'startsWithRun': startsWithRun,
      'warmupSeconds': warmupSeconds,
      'warmupIsRun': warmupIsRun,
      'progressLevel': level,
      'completedWorkouts': 0,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Atualiza carga / series / reps / unidade de um exercicio do usuario.
  Future<void> updateTrainingData(
    String userExerciseId, {
    required double weight,
    required int sets,
    required int reps,
    required String weightUnit,
  }) {
    return _userExercises.doc(userExerciseId).update({
      'currentWeight': weight,
      'currentSets': sets,
      'currentReps': reps,
      'weightUnit': weightUnit,
      'updatedAt': FieldValue.serverTimestamp(),
      'current_weight': FieldValue.delete(),
      'current_sets': FieldValue.delete(),
      'current_reps': FieldValue.delete(),
      'weight_unit': FieldValue.delete(),
    });
  }

  /// Grava o progresso calculado por `UserExercise.applyCompletedWorkout`.
  Future<void> saveProgress(UserExercise userExercise) {
    return _userExercises
        .doc(userExercise.id)
        .update(userExercise.toProgressMap());
  }

  /// Aplica a progressao escolhida no modal de sugestao.
  Future<void> applyProgression(
    String userExerciseId, {
    required double weight,
    required int reps,
    required int level,
  }) {
    return _userExercises.doc(userExerciseId).update({
      'currentWeight': weight,
      'currentReps': reps,
      'progressLevel': level,
      'completedWorkouts': 0,
      'updatedAt': FieldValue.serverTimestamp(),
      'current_weight': FieldValue.delete(),
      'current_reps': FieldValue.delete(),
      'progress_level': FieldValue.delete(),
      'completed_workouts': FieldValue.delete(),
    });
  }

  /// Atualiza a definicao do exercicio (nome, categoria, midia).
  ///
  /// No React essa funcao existia no store mas a tela de detalhe chamava um
  /// stub local com `TODO` — editar mostrava "sucesso" e nao salvava nada.
  Future<void> updateExerciseDetails(Exercise exercise) {
    return _exercises.doc(exercise.id).update(exercise.toMap());
  }

  /// Remove o vinculo do usuario com o exercicio. A definicao em
  /// `exercises` so e apagada se for personalizada e nao estiver em uso por
  /// mais ninguem.
  Future<void> deleteUserExercise(UserExercise userExercise) async {
    await _userExercises.doc(userExercise.id).delete();

    if (!userExercise.exercise.isCustom) return;

    final others =
        await _userExercises
            .where('exerciseId', isEqualTo: userExercise.exerciseId)
            .limit(1)
            .get();
    if (others.docs.isEmpty) {
      await _exercises.doc(userExercise.exerciseId).delete();
    }
  }
}
