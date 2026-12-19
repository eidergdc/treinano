import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/core/theme/app_colors.dart';
import 'package:treinano_app/core/theme/app_theme.dart';
import 'package:treinano_app/data/models/exercise.dart';
import 'package:treinano_app/data/models/user_exercise.dart';
import 'package:treinano_app/data/models/workout.dart';
import 'package:treinano_app/features/workout/cardio_editor.dart';
import 'package:treinano_app/features/workout/cardio_session.dart';

const _corrida = Exercise(
  id: 'ex1',
  name: 'Corrida na esteira',
  category: 'Cardio',
  kind: ExerciseKind.cardio,
);

/// A rotina do usuário: 5 min de aquecimento caminhando, depois 3 correndo /
/// 2 caminhando até fechar 30 minutos.
CardioSession _sessao({
  required DateTime inicio,
  int run = 180,
  int walk = 120,
  int total = 1800,
  int aquecimento = 300,
  bool aquecimentoCorrendo = false,
  bool comecaCorrendo = true,
}) {
  return CardioSession(
    workoutExerciseId: 'we1',
    startedAt: inicio,
    runSeconds: run,
    walkSeconds: walk,
    totalSeconds: total,
    startsWithRun: comecaCorrendo,
    warmupSeconds: aquecimento,
    warmupIsRun: aquecimentoCorrendo,
  );
}

/// Abre o editor de tempos, executa [interagir] e devolve o que foi salvo.
Future<CardioPlanResult?> _editar(
  WidgetTester tester, {
  required int runSeconds,
  required int walkSeconds,
  required int totalSeconds,
  bool startsWithRun = true,
  int warmupSeconds = 0,
  bool warmupIsRun = false,
  Future<void> Function(WidgetTester tester)? interagir,
}) async {
  CardioPlanResult? salvo;

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(isDark: true, accent: AppColors.primary),
      home: Builder(
        builder:
            (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    salvo = await showCardioEditor(
                      context,
                      name: 'Corrida',
                      runSeconds: runSeconds,
                      walkSeconds: walkSeconds,
                      totalSeconds: totalSeconds,
                      startsWithRun: startsWithRun,
                      warmupSeconds: warmupSeconds,
                      warmupIsRun: warmupIsRun,
                    );
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
    ),
  );

  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();

  if (interagir != null) await interagir(tester);

  await tester.tap(find.text('Salvar'));
  await tester.pumpAndSettle();

  return salvo;
}

/// Toca uma vez no "+" do seletor de aquecimento.
Future<void> _somarAquecimento(WidgetTester tester) async {
  final seletor = find.ancestor(
    of: find.text('Aquecimento'),
    matching: find.byType(Row),
  );
  final mais =
      find
          .descendant(
            of: seletor,
            matching: find.byIcon(Icons.add_circle_outline),
          )
          .first;
  await tester.scrollUntilVisible(mais, 80);
  await tester.tap(mais);
  await tester.pumpAndSettle();
}

void main() {
  final t0 = DateTime(2026, 11, 3, 7);
  DateTime em(int segundos) => t0.add(Duration(seconds: segundos));

  group('o editor devolve o que foi escolhido', () {
    testWidgets('a ordem das fases sobrevive ao Salvar', (tester) async {
      // Era o bug: escolher "Caminhando" e salvar devolvia um resultado
      // sem o campo, então a corrida voltava a começar correndo.
      final salvo = await _editar(
        tester,
        runSeconds: 180,
        walkSeconds: 120,
        totalSeconds: 1800,
        interagir: (tester) async {
          await tester.tap(
            find.descendant(
              of: find.byType(SegmentedButton<bool>),
              matching: find.text('Caminhando'),
            ),
          );
          await tester.pumpAndSettle();
        },
      );

      expect(salvo, isNotNull);
      expect(salvo!.startsWithRun, isFalse);
      expect(salvo.runSeconds, 180);
      expect(salvo.walkSeconds, 120);
    });

    testWidgets('salvar sem mexer em nada preserva a escolha anterior', (
      tester,
    ) async {
      final salvo = await _editar(
        tester,
        runSeconds: 180,
        walkSeconds: 120,
        totalSeconds: 1800,
        startsWithRun: false,
        warmupSeconds: 300,
      );

      expect(salvo!.startsWithRun, isFalse);
      expect(salvo.warmupSeconds, 300);
      expect(salvo.warmupIsRun, isFalse);
    });

    testWidgets('o aquecimento volta no resultado', (tester) async {
      final salvo = await _editar(
        tester,
        runSeconds: 180,
        walkSeconds: 120,
        totalSeconds: 1800,
        interagir: (tester) async {
          // Um toque no "+" do aquecimento: de 0 para 1 minuto.
          await _somarAquecimento(tester);
        },
      );

      expect(salvo!.warmupSeconds, kCardioWarmupStep);
      expect(salvo.warmupIsRun, isFalse);
    });

    testWidgets('o tipo do aquecimento só aparece quando há aquecimento', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(isDark: true, accent: AppColors.primary),
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed:
                          () => showCardioEditor(
                            context,
                            name: 'Corrida',
                            runSeconds: 180,
                            walkSeconds: 120,
                            totalSeconds: 1800,
                          ),
                      child: const Text('abrir'),
                    ),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      expect(find.text('Aquecer andando'), findsNothing);

      await _somarAquecimento(tester);

      expect(find.text('Aquecer andando'), findsOneWidget);
      expect(find.text('Aquecer correndo'), findsOneWidget);
    });
  });

  group('aquecimento no cronômetro', () {
    final s = _sessao(inicio: t0);

    test('abre aquecendo, não correndo', () {
      expect(s.isWarmup(now: em(0)), isTrue);
      expect(s.phase(now: em(0)), CardioPhase.walking);
      expect(s.remainingInPhase(now: em(0)), 300);
    });

    test('o aquecimento acaba e o primeiro intervalo começa', () {
      expect(s.isWarmup(now: em(299)), isTrue);
      expect(s.isWarmup(now: em(300)), isFalse);
      expect(s.phase(now: em(300)), CardioPhase.running);
      expect(s.remainingInPhase(now: em(300)), 180);
    });

    test('os intervalos seguem a partir do fim do aquecimento', () {
      // 5min de aquecimento + 3min correndo = 8min; aí vem a caminhada.
      expect(s.phase(now: em(479)), CardioPhase.running);
      expect(s.phase(now: em(480)), CardioPhase.walking);
      expect(s.remainingInPhase(now: em(480)), 120);
      // E o ciclo seguinte volta a correr aos 10min.
      expect(s.phase(now: em(600)), CardioPhase.running);
    });

    test('o aquecimento não conta como volta', () {
      expect(s.currentCycle(now: em(0)), 1);
      expect(s.currentCycle(now: em(300)), 1);
      expect(s.currentCycle(now: em(599)), 1);
      expect(s.currentCycle(now: em(600)), 2);
    });

    test('o aquecimento sai de dentro da duração total', () {
      // 30 min no total, não 35: o treino termina na mesma hora.
      expect(s.isFinished(now: em(1799)), isFalse);
      expect(s.isFinished(now: em(1800)), isTrue);
      expect(s.intervalSeconds, 1500);
    });

    test('aquecer correndo também funciona', () {
      final c = _sessao(inicio: t0, aquecimentoCorrendo: true);
      expect(c.phase(now: em(0)), CardioPhase.running);
      expect(c.phase(now: em(300)), CardioPhase.running);
      expect(c.remainingInPhase(now: em(0)), 300);
    });

    test('aquecer andando antes de intervalos que também abrem andando', () {
      // Caso delicado: duas fases seguidas do mesmo tipo. O tempo restante
      // tem de zerar no fim do aquecimento, não emendar os dois.
      final c = _sessao(inicio: t0, comecaCorrendo: false);
      expect(c.remainingInPhase(now: em(299)), 1);
      expect(c.isWarmup(now: em(300)), isFalse);
      expect(c.phase(now: em(300)), CardioPhase.walking);
      expect(c.remainingInPhase(now: em(300)), 120);
    });

    test('sem aquecimento nada muda', () {
      final c = _sessao(inicio: t0, aquecimento: 0);
      expect(c.isWarmup(now: em(0)), isFalse);
      expect(c.phase(now: em(0)), CardioPhase.running);
      expect(c.currentCycle(now: em(300)), 2);
    });

    test('aquecimento + corrida contínua', () {
      final c = _sessao(inicio: t0, run: 1500, walk: 0, aquecimento: 300);
      expect(c.phase(now: em(0)), CardioPhase.walking);
      expect(c.remainingInPhase(now: em(0)), 300);
      expect(c.phase(now: em(300)), CardioPhase.running);
      // Depois de aquecer, corre os 25 minutos que sobraram, sem parar.
      expect(c.remainingInPhase(now: em(300)), 1500);
      expect(c.phaseProgress(now: em(1050)), closeTo(0.5, 0.01));
    });

    test('a pausa não bagunça o aquecimento', () {
      final c = _sessao(inicio: t0).pause(now: em(60)).resume(now: em(360));
      expect(c.isWarmup(now: em(420)), isTrue); // 120s de treino efetivo
      expect(c.remainingInPhase(now: em(420)), 180);
    });
  });

  group('qual é a próxima fase', () {
    test('depois do aquecimento vem o primeiro intervalo', () {
      final s = _sessao(inicio: t0);
      expect(s.nextPhase(now: em(0)), CardioPhase.running);
      expect(s.nextPhase(now: em(300)), CardioPhase.walking);
      expect(s.nextPhase(now: em(480)), CardioPhase.running);
    });

    test('a última fase aponta para o fim', () {
      final s = _sessao(inicio: t0);
      expect(s.nextPhase(now: em(1790)), CardioPhase.done);
    });

    test('aquecer andando antes de andar aponta para a caminhada', () {
      final s = _sessao(inicio: t0, comecaCorrendo: false);
      expect(s.nextPhase(now: em(0)), CardioPhase.walking);
    });
  });

  group('aquecimento no banco', () {
    test('a sessão sobrevive ao JSON', () {
      final original = _sessao(inicio: t0, aquecimentoCorrendo: true);
      final volta = CardioSession.fromJson(original.toJson())!;
      expect(volta.warmupSeconds, 300);
      expect(volta.warmupIsRun, isTrue);
      expect(volta.phase(now: em(0)), CardioPhase.running);
    });

    test('sessões antigas sem os campos não têm aquecimento', () {
      final json =
          _sessao(inicio: t0).toJson()
            ..remove('warmupSeconds')
            ..remove('warmupIsRun');
      final volta = CardioSession.fromJson(json)!;
      expect(volta.warmupSeconds, 0);
      expect(volta.warmupIsRun, isFalse);
    });

    test('o Firestore devolve a ordem das fases que foi gravada', () {
      // Era o segundo furo: `fromMap` não lia `startsWithRun`, então mesmo
      // quando o campo estava gravado a leitura o trocava pelo padrão.
      final lido = UserExercise.fromMap('ue1', {
        'userId': 'u1',
        'runSeconds': 180,
        'walkSeconds': 120,
        'startsWithRun': false,
        'warmupSeconds': 300,
        'warmupIsRun': false,
      }, exercise: _corrida);

      expect(lido.startsWithRun, isFalse);
      expect(lido.warmupSeconds, 300);
      expect(lido.warmupIsRun, isFalse);
    });

    test('também na grafia snake_case do app antigo', () {
      final lido = UserExercise.fromMap('ue1', {
        'user_id': 'u1',
        'starts_with_run': false,
        'warmup_seconds': 600,
        'warmup_is_run': true,
      }, exercise: _corrida);

      expect(lido.startsWithRun, isFalse);
      expect(lido.warmupSeconds, 600);
      expect(lido.warmupIsRun, isTrue);
    });

    test('documentos sem os campos mantêm o padrão', () {
      final lido = UserExercise.fromMap('ue1', {
        'userId': 'u1',
      }, exercise: _corrida);
      expect(lido.startsWithRun, isTrue);
      expect(lido.warmupSeconds, 0);
      expect(lido.warmupIsRun, isFalse);
    });

    test('a escrita de progresso grava os três campos', () {
      final plano = UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _corrida,
        startsWithRun: false,
        warmupSeconds: 300,
        warmupIsRun: false,
      );
      final gravado = plano.toProgressMap();
      expect(gravado['startsWithRun'], isFalse);
      expect(gravado['warmupSeconds'], 300);
      expect(gravado['warmupIsRun'], isFalse);
    });

    test('o treino leva o aquecimento do exercício', () {
      final plano = UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _corrida,
        startsWithRun: false,
        warmupSeconds: 300,
      );
      final noTreino = WorkoutExercise.fromUserExercise(plano, id: 'we1');
      expect(noTreino.startsWithRun, isFalse);
      expect(noTreino.warmupSeconds, 300);
      expect(noTreino.warmupIsRun, isFalse);

      // E sobrevive à ida e volta pelo histórico.
      final volta = WorkoutExercise.fromMap(noTreino.toMap(plano));
      expect(volta.startsWithRun, isFalse);
      expect(volta.warmupSeconds, 300);
    });
  });

  group('o aquecimento não se mistura com a evolução', () {
    test('evoluir mexe nos intervalos, não no aquecimento', () {
      final plano = UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _corrida,
        completedWorkouts: 9,
        startsWithRun: false,
        warmupSeconds: 300,
      );
      final r = plano.applyCompletedWorkout();

      expect(r.reachedMilestone, isTrue);
      expect(r.userExercise.runSeconds, 210);
      expect(r.userExercise.walkSeconds, 90);
      // O aquecimento e a ordem escolhida ficam como estavam.
      expect(r.userExercise.warmupSeconds, 300);
      expect(r.userExercise.startsWithRun, isFalse);
    });

    test('o rótulo do aquecimento descreve o que foi configurado', () {
      final plano = UserExercise(
        id: 'ue1',
        userId: 'u1',
        exerciseId: 'ex1',
        exercise: _corrida,
        warmupSeconds: 300,
      );
      expect(plano.cardioWarmupLabel, '5min caminhando');
      expect(
        plano.copyWith(warmupIsRun: true).cardioWarmupLabel,
        '5min correndo',
      );
      expect(plano.copyWith(warmupSeconds: 0).cardioWarmupLabel, '');
      expect(plano.hasWarmup, isTrue);
      expect(plano.intervalSeconds, 1500);
    });
  });
}
