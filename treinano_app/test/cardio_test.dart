import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/data/models/exercise.dart';
import 'package:treinano_app/data/models/user_exercise.dart';
import 'package:treinano_app/data/models/workout.dart';
import 'package:treinano_app/features/workout/cardio_session.dart';

const _corrida = Exercise(
  id: 'ex1',
  name: 'Corrida na esteira',
  category: 'Cardio',
  kind: ExerciseKind.cardio,
);

UserExercise _plano({
  int run = 180,
  int walk = 120,
  int total = 1800,
  int completados = 0,
  int nivel = 0,
}) {
  return UserExercise(
    id: 'ue1',
    userId: 'u1',
    exerciseId: 'ex1',
    exercise: _corrida,
    runSeconds: run,
    walkSeconds: walk,
    totalSeconds: total,
    completedWorkouts: completados,
    progressLevel: nivel,
  );
}

CardioSession _sessao({
  int run = 180,
  int walk = 120,
  int total = 1800,
  bool comecaCorrendo = true,
  required DateTime inicio,
}) {
  return CardioSession(
    workoutExerciseId: 'we1',
    startedAt: inicio,
    runSeconds: run,
    walkSeconds: walk,
    totalSeconds: total,
    startsWithRun: comecaCorrendo,
  );
}

void main() {
  final t0 = DateTime(2026, 11, 2, 7);
  DateTime em(int segundos) => t0.add(Duration(seconds: segundos));

  group('fases do intervalo', () {
    final s = _sessao(inicio: t0); // 3min correndo / 2min andando / 30min

    test('começa correndo', () {
      expect(s.phase(now: em(0)), CardioPhase.running);
      expect(s.remainingInPhase(now: em(0)), 180);
    });

    test('vira caminhada aos 3 minutos', () {
      expect(s.phase(now: em(179)), CardioPhase.running);
      expect(s.phase(now: em(180)), CardioPhase.walking);
      expect(s.remainingInPhase(now: em(180)), 120);
    });

    test('volta a correr no fim do ciclo', () {
      expect(s.phase(now: em(299)), CardioPhase.walking);
      expect(s.phase(now: em(300)), CardioPhase.running);
      expect(s.currentCycle(now: em(300)), 2);
    });

    test('conta as voltas', () {
      expect(s.currentCycle(now: em(0)), 1);
      expect(s.currentCycle(now: em(299)), 1);
      expect(s.currentCycle(now: em(600)), 3);
    });

    test('termina na duração total', () {
      expect(s.isFinished(now: em(1799)), isFalse);
      expect(s.isFinished(now: em(1800)), isTrue);
      expect(s.phase(now: em(1800)), CardioPhase.done);
    });

    test('a última fase não passa do fim da sessão', () {
      // Aos 29min50s restam 10s de treino, não os 130s que faltariam
      // para fechar o ciclo.
      expect(s.remainingInPhase(now: em(1790)), 10);
    });

    test('corrida contínua não tem fase de caminhada', () {
      final c = _sessao(inicio: t0, run: 1800, walk: 0, total: 1800);
      expect(c.phase(now: em(0)), CardioPhase.running);
      expect(c.phase(now: em(900)), CardioPhase.running);
      expect(c.remainingInPhase(now: em(900)), 900);
    });
  });

  group('começando pela caminhada', () {
    // 2min andando -> 3min correndo, repetindo.
    final s = _sessao(inicio: t0, comecaCorrendo: false);

    test('abre caminhando', () {
      expect(s.phase(now: em(0)), CardioPhase.walking);
      expect(s.remainingInPhase(now: em(0)), 120);
    });

    test('passa a correr quando a caminhada acaba', () {
      expect(s.phase(now: em(119)), CardioPhase.walking);
      expect(s.phase(now: em(120)), CardioPhase.running);
      expect(s.remainingInPhase(now: em(120)), 180);
    });

    test('volta a caminhar no ciclo seguinte', () {
      expect(s.phase(now: em(299)), CardioPhase.running);
      expect(s.phase(now: em(300)), CardioPhase.walking);
      expect(s.currentCycle(now: em(300)), 2);
    });

    test('o ciclo tem a mesma duração dos dois jeitos', () {
      final correndoPrimeiro = _sessao(inicio: t0);
      expect(s.cycleSeconds, correndoPrimeiro.cycleSeconds);
    });

    test('sem caminhada, a ordem não importa', () {
      final c = _sessao(
        inicio: t0,
        run: 1800,
        walk: 0,
        total: 1800,
        comecaCorrendo: false,
      );
      expect(c.phase(now: em(0)), CardioPhase.running);
      expect(c.phase(now: em(900)), CardioPhase.running);
    });

    test('sobrevive ao JSON', () {
      final volta = CardioSession.fromJson(s.toJson())!;
      expect(volta.startsWithRun, isFalse);
      expect(volta.phase(now: em(0)), CardioPhase.walking);
    });

    test('sessões antigas sem o campo continuam começando correndo', () {
      final json = s.toJson()..remove('startsWithRun');
      final volta = CardioSession.fromJson(json)!;
      expect(volta.startsWithRun, isTrue);
    });
  });

  group('pausa', () {
    test('congela o tempo decorrido', () {
      final s = _sessao(inicio: t0).pause(now: em(60));
      // Mesmo 5 minutos depois, continuam 60s percorridos.
      expect(s.elapsed(now: em(360)), 60);
      expect(s.isPaused, isTrue);
    });

    test('retomar desconta o tempo parado', () {
      final s = _sessao(
        inicio: t0,
      ).pause(now: em(60)).resume(now: em(360)); // 5 min parado

      expect(s.isPaused, isFalse);
      expect(s.elapsed(now: em(420)), 120); // 60 antes + 60 depois
      expect(s.phase(now: em(420)), CardioPhase.running);
    });
  });

  group('evolução a cada 10 sessões', () {
    test('antes das 10, só conta', () {
      final r = _plano(completados: 4).applyCompletedWorkout();
      expect(r.reachedMilestone, isFalse);
      expect(r.userExercise.completedWorkouts, 5);
      expect(r.userExercise.runSeconds, 180);
      expect(r.userExercise.walkSeconds, 120);
    });

    test('na décima, 30s migram da caminhada para a corrida', () {
      final r = _plano(completados: 9).applyCompletedWorkout();
      expect(r.reachedMilestone, isTrue);
      expect(r.userExercise.runSeconds, 210); // 3min30
      expect(r.userExercise.walkSeconds, 90); // 1min30
      expect(r.userExercise.completedWorkouts, 0);
      expect(r.userExercise.progressLevel, 1);
    });

    test('a duração total nunca muda', () {
      var atual = _plano(total: 1800);
      for (var i = 0; i < 60; i++) {
        atual = atual.applyCompletedWorkout().userExercise;
        expect(atual.totalSeconds, 1800);
      }
    });

    test('caminha até a corrida contínua e para lá', () {
      // 120s de caminhada = 4 evoluções de 30s.
      var atual = _plano(run: 180, walk: 120);
      for (var evolucao = 0; evolucao < 4; evolucao++) {
        for (var treino = 0; treino < 10; treino++) {
          atual = atual.applyCompletedWorkout().userExercise;
        }
      }
      expect(atual.walkSeconds, 0);
      expect(atual.runSeconds, 300);
      expect(atual.runsContinuously, isTrue);

      // Mais 10 treinos não quebram nada nem viram caminhada negativa.
      for (var i = 0; i < 10; i++) {
        atual = atual.applyCompletedWorkout().userExercise;
      }
      expect(atual.walkSeconds, 0);
      expect(atual.runSeconds, 300);
    });

    test('uma caminhada menor que o passo zera sem ficar negativa', () {
      final r =
          _plano(run: 300, walk: 20, completados: 9).applyCompletedWorkout();
      expect(r.userExercise.walkSeconds, 0);
      expect(r.userExercise.runSeconds, 320);
    });

    test('a progressão de musculação não é afetada', () {
      final peso = UserExercise(
        id: 'ue2',
        userId: 'u1',
        exerciseId: 'ex2',
        exercise: const Exercise(id: 'ex2', name: 'Supino', category: 'Peito'),
        currentWeight: 100,
        currentReps: 8,
        completedWorkouts: 9,
      );
      final r = peso.applyCompletedWorkout();
      expect(r.userExercise.currentReps, 10);
      expect(r.userExercise.runSeconds, kCardioDefaultRun);
    });
  });

  group('o que conta como concluído', () {
    WorkoutExercise comFeitos(int feitos, {int total = 1800}) {
      return WorkoutExercise(
        id: 'we1',
        userExerciseId: 'ue1',
        exercise: _corrida,
        sets: const [],
        runSeconds: 180,
        walkSeconds: 120,
        totalSeconds: total,
        cardioDoneSeconds: feitos,
      );
    }

    test('a sessão inteira conta', () {
      expect(comFeitos(1800).isFullyCompleted, isTrue);
    });

    test('tolera 30 segundos de folga', () {
      expect(comFeitos(1775).isFullyCompleted, isTrue);
      expect(comFeitos(1769).isFullyCompleted, isFalse);
    });

    test('parar na metade não conta para a evolução', () {
      final meio = comFeitos(900);
      expect(meio.isFullyCompleted, isFalse);
      expect(meio.isStarted, isTrue);
    });

    test('não começar não conta como iniciado', () {
      expect(comFeitos(0).isStarted, isFalse);
    });

    test('corrida não entra no volume de carga', () {
      expect(comFeitos(1800).volume, 0);
      expect(comFeitos(1800).completedSets, 0);
    });
  });

  group('persistência', () {
    test('a sessão sobrevive a ida e volta em JSON', () {
      final original = _sessao(inicio: t0).pause(now: em(60));
      final volta = CardioSession.fromJson(original.toJson())!;

      expect(volta.startedAt, original.startedAt);
      expect(volta.runSeconds, 180);
      expect(volta.walkSeconds, 120);
      expect(volta.totalSeconds, 1800);
      expect(volta.isPaused, isTrue);
      expect(volta.elapsed(now: em(600)), 60);
    });

    test('o tipo do exercício sobrevive ao Firestore', () {
      final lido = Exercise.fromMap('ex1', {
        'name': 'Corrida',
        'category': 'Cardio',
        'kind': 'cardio',
      });
      expect(lido.isCardio, isTrue);

      // Documentos antigos, sem o campo, continuam sendo musculação.
      final antigo = Exercise.fromMap('ex2', {'name': 'Supino'});
      expect(antigo.isCardio, isFalse);
      expect(antigo.kind, ExerciseKind.strength);
    });

    test('os tempos sobrevivem ao Firestore em qualquer grafia', () {
      final camel = UserExercise.fromMap('ue1', {
        'userId': 'u1',
        'runSeconds': 240,
        'walkSeconds': 60,
      }, exercise: _corrida);
      expect(camel.runSeconds, 240);
      expect(camel.walkSeconds, 60);

      final snake = UserExercise.fromMap('ue1', {
        'userId': 'u1',
        'run_seconds': 240,
        'walk_seconds': 60,
      }, exercise: _corrida);
      expect(snake.runSeconds, 240);
      expect(snake.walkSeconds, 60);
    });
  });

  group('rótulos', () {
    test('descrevem o plano em português', () {
      expect(_plano().cardioSchemeLabel, '3min correndo · 2min andando');
      expect(
        _plano(run: 210, walk: 90).cardioSchemeLabel,
        '3min30 correndo · 1min30 andando',
      );
      expect(_plano(walk: 0).cardioSchemeLabel, 'corrida contínua');
    });

    test('refletem a ordem escolhida', () {
      final andandoPrimeiro = _plano().copyWith(startsWithRun: false);
      expect(andandoPrimeiro.cardioSchemeLabel, '2min andando · 3min correndo');
    });

    test('mostram o próximo degrau', () {
      expect(_plano().cardioNextStepLabel, '3min30 correndo · 1min30 andando');
      expect(
        _plano(walk: 0).cardioNextStepLabel,
        'corrida contínua — meta atingida',
      );
    });
  });
}
