import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_exercise.dart';
import '../models/workout.dart';

/// Acesso a colecao `workout_history`.
class WorkoutRepository {
  WorkoutRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _history =>
      _db.collection('workout_history');

  /// Historico em tempo real, do mais recente para o mais antigo.
  ///
  /// Filtra so por `userId` e ordena no cliente, de proposito: assim a
  /// consulta nao depende de um indice composto que ainda nao existe no
  /// projeto Firebase, e o app funciona com o banco exatamente como esta
  /// hoje. Para habilitar paginacao no servidor mais tarde, crie o indice
  /// `userId` + `startTime` (ha um `firestore.indexes.json` pronto na raiz
  /// do projeto) e troque por [watchHistoryPaged].
  Stream<List<WorkoutSession>> watchHistory(String userId) {
    return _history.where('userId', isEqualTo: userId).snapshots().map((s) {
      final list = s.docs.map(WorkoutSession.fromDoc).toList();
      list.sort((a, b) => b.startTime.compareTo(a.startTime));
      return list;
    });
  }

  /// Versao com ordenacao no servidor — exige o indice composto
  /// `userId` (asc) + `startTime` (desc).
  Stream<List<WorkoutSession>> watchHistoryPaged(
    String userId, {
    int limit = 300,
  }) {
    return _history
        .where('userId', isEqualTo: userId)
        .orderBy('startTime', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(WorkoutSession.fromDoc).toList());
  }

  Future<List<WorkoutSession>> fetchHistory(String userId) async {
    final snapshot = await _history.where('userId', isEqualTo: userId).get();
    final list = snapshot.docs.map(WorkoutSession.fromDoc).toList();
    list.sort((a, b) => b.startTime.compareTo(a.startTime));
    return list;
  }

  /// Salva o treino concluido e atualiza o progresso dos exercicios
  /// totalmente completados — tudo numa escrita atomica.
  ///
  /// No React isso eram N+1 escritas independentes com `Promise.allSettled`:
  /// se uma falhasse no meio, o treino era salvo mas o progresso ficava
  /// parcialmente aplicado, sem como saber quais.
  Future<String> saveWorkout({
    required WorkoutSession session,
    required Map<String, UserExercise> sources,
    required List<UserExercise> progressUpdates,
  }) async {
    final workoutRef = _history.doc();
    final batch = _db.batch();

    batch.set(workoutRef, session.toMap(sources));

    for (final updated in progressUpdates) {
      batch.update(
        _db.collection('user_exercises').doc(updated.id),
        updated.toProgressMap(),
      );
    }

    await batch.commit();
    return workoutRef.id;
  }

  Future<void> deleteWorkout(String workoutId) =>
      _history.doc(workoutId).delete();
}
