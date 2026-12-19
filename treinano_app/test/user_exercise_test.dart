import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/data/models/exercise.dart';
import 'package:treinano_app/data/models/user_exercise.dart';

Exercise _exercise() =>
    const Exercise(id: 'ex1', name: 'Supino reto', category: 'Peito');

void main() {
  group('leitura tolerante do Firestore', () {
    test('lê documentos em snake_case (gravados por createCustomExercise)', () {
      final userExercise = UserExercise.fromMap('ue1', {
        'userId': 'u1',
        'exerciseId': 'ex1',
        'current_weight': 40.0,
        'starting_weight': 40.0,
        'current_sets': 3,
        'current_reps': 8,
        'progress_level': 1,
        'completed_workouts': 4,
        'weight_unit': 'kg',
      }, exercise: _exercise());

      // Este era o bug central do app React: updateExerciseProgress lia
      // camelCase, não encontrava nada, e zerava a carga do exercício.
      expect(userExercise.currentWeight, 40.0);
      expect(userExercise.progressLevel, 1);
      expect(userExercise.completedWorkouts, 4);
      expect(userExercise.weightUnit, 'kg');
    });

    test('lê documentos em camelCase', () {
      final userExercise = UserExercise.fromMap('ue1', {
        'userId': 'u1',
        'exerciseId': 'ex1',
        'currentWeight': 25.0,
        'currentSets': 4,
        'currentReps': 10,
        'progressLevel': 1,
        'completedWorkouts': 9,
        'weightUnit': 'lbs',
      }, exercise: _exercise());

      expect(userExercise.currentWeight, 25.0);
      expect(userExercise.currentSets, 4);
      expect(userExercise.completedWorkouts, 9);
    });

    test('usa os mesmos defaults do React quando o campo não existe', () {
      final userExercise = UserExercise.fromMap('ue1', {
        'userId': 'u1',
        'exerciseId': 'ex1',
      }, exercise: _exercise());

      expect(userExercise.currentWeight, 0);
      expect(userExercise.currentSets, 3);
      expect(userExercise.currentReps, 8);
      expect(userExercise.progressLevel, 0);
      expect(userExercise.weightUnit, 'lbs');
    });

    test('a gravação canônica apaga as chaves snake_case antigas', () {
      final map =
          UserExercise.fromMap('ue1', {
            'userId': 'u1',
            'exerciseId': 'ex1',
            'current_weight': 10.0,
          }, exercise: _exercise()).toProgressMap();

      expect(map['currentWeight'], 10.0);
      expect(map.containsKey('current_weight'), isTrue);
      // O valor é um FieldValue.delete(), não um número.
      expect(map['current_weight'], isNot(10.0));
    });
  });

  group('progressão a cada 10 treinos', () {
    UserExercise base({
      int level = 0,
      int completed = 0,
      double weight = 20,
      String unit = 'kg',
    }) {
      return UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _exercise(),
        currentWeight: weight,
        currentSets: 3,
        currentReps: UserExercise.repsForLevel(level),
        progressLevel: level,
        completedWorkouts: completed,
        weightUnit: unit,
      );
    }

    test('apenas incrementa o contador antes dos 10', () {
      final outcome = base(completed: 5).applyCompletedWorkout();

      expect(outcome.reachedMilestone, isFalse);
      expect(outcome.userExercise.completedWorkouts, 6);
      expect(outcome.userExercise.progressLevel, 0);
      expect(outcome.userExercise.currentReps, 8);
    });

    test('ao fechar 10 treinos no nível 0, vai para 10 repetições', () {
      final outcome = base(completed: 9).applyCompletedWorkout();

      expect(outcome.reachedMilestone, isTrue);
      expect(outcome.userExercise.progressLevel, 1);
      expect(outcome.userExercise.currentReps, 10);
      expect(outcome.userExercise.completedWorkouts, 0);
      expect(outcome.userExercise.currentWeight, 20);
    });

    test('nível 1 evolui para 12 repetições', () {
      final outcome = base(level: 1, completed: 9).applyCompletedWorkout();

      expect(outcome.userExercise.progressLevel, 2);
      expect(outcome.userExercise.currentReps, 12);
    });

    test('nível 2 sobe a carga e reinicia o ciclo em 8 repetições', () {
      final outcome = base(level: 2, completed: 9).applyCompletedWorkout();

      expect(outcome.userExercise.progressLevel, 0);
      expect(outcome.userExercise.currentReps, 8);
      expect(outcome.userExercise.currentWeight, 22.5);
      expect(outcome.userExercise.completedWorkouts, 0);
    });

    test('o incremento de carga respeita a unidade', () {
      final emKg =
          base(
            level: 2,
            completed: 9,
            weight: 20,
            unit: 'kg',
          ).applyCompletedWorkout();
      final emLbs =
          base(
            level: 2,
            completed: 9,
            weight: 20,
            unit: 'lbs',
          ).applyCompletedWorkout();

      // O React somava 2.5 sempre e escrevia "kg" no log mesmo em lbs.
      expect(emKg.userExercise.currentWeight, 22.5);
      expect(emLbs.userExercise.currentWeight, 25.0);
    });

    test('o estado anterior fica disponível para o modal de progressão', () {
      final outcome = base(completed: 9, weight: 30).applyCompletedWorkout();

      expect(outcome.previous.currentReps, 8);
      expect(outcome.previous.currentWeight, 30);
      expect(outcome.userExercise.currentReps, 10);
    });
  });

  group('rótulos', () {
    test('nextStepLabel mostra o próximo esquema de repetições', () {
      final exercise = UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _exercise(),
        currentSets: 3,
        currentReps: 8,
        weightUnit: 'kg',
      );

      expect(exercise.nextStepLabel, '3x10');
    });

    test('no nível 2 o próximo passo mostra a carga nova', () {
      final exercise = UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _exercise(),
        currentSets: 3,
        currentReps: 12,
        progressLevel: 2,
        currentWeight: 50,
        weightUnit: 'kg',
      );

      expect(exercise.nextStepLabel, '3x8 (52.5 kg)');
    });
  });
}
