import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/core/theme/app_colors.dart';
import 'package:treinano_app/core/theme/app_theme.dart';
import 'package:treinano_app/data/models/exercise.dart';
import 'package:treinano_app/data/models/user_exercise.dart';
import 'package:treinano_app/features/workout/progression_sheet.dart';

UserExercise _exercicio({
  required int nivel,
  required double peso,
  String unidade = 'lbs',
}) {
  return UserExercise(
    id: 'ue1',
    userId: 'u1',
    exerciseId: 'ex1',
    exercise: const Exercise(id: 'ex1', name: 'Supino', category: 'Peito'),
    currentWeight: peso,
    currentSets: 3,
    currentReps: UserExercise.repsForLevel(nivel),
    progressLevel: nivel,
    completedWorkouts: 9,
    weightUnit: unidade,
  );
}

/// Avança os frames sem esperar tudo assentar.
///
/// `pumpAndSettle` não serve aqui: o ConfettiWidget do modal anima de forma
/// contínua, então nunca existe um frame "parado" para ele voltar.
Future<void> _assentar(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Abre o modal e devolve a escolha feita.
Future<ProgressionChoice?> _abrirEEscolher(
  WidgetTester tester, {
  required ProgressionOutcome outcome,
  String? tocarEm,
}) async {
  ProgressionChoice? resultado;

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(isDark: true, accent: AppColors.primary),
      home: Builder(
        builder:
            (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    resultado = await showProgressionSheet(
                      context,
                      outcome: outcome,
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
  await _assentar(tester);

  if (tocarEm != null) {
    await tester.tap(find.text(tocarEm));
    await _assentar(tester);
  }

  await tester.tap(find.text('Aplicar progressão'));
  await _assentar(tester);

  return resultado;
}

void main() {
  group('modal de progressão', () {
    testWidgets('aplicar sem mexer em nada NÃO reduz a carga que já subiu', (
      tester,
    ) async {
      // Nível 2 fechando o ciclo: a regra manda subir a carga.
      // 100 lbs -> 105 lbs, voltando para 3x8.
      final outcome = _exercicio(nivel: 2, peso: 100).applyCompletedWorkout();
      expect(outcome.reachedMilestone, isTrue);
      expect(outcome.userExercise.currentWeight, 105);

      final escolha = await _abrirEEscolher(tester, outcome: outcome);

      // Este era o bug: a opção pré-selecionada gravava
      // `_previous.currentWeight` (100) e desfazia o aumento.
      expect(escolha, isNotNull);
      expect(escolha!.weight, 105);
      expect(escolha.reps, 8);
      expect(escolha.level, 0);
    });

    testWidgets('nenhuma opção oferecida diminui a carga', (tester) async {
      for (final nivel in [0, 1, 2]) {
        final outcome =
            _exercicio(nivel: nivel, peso: 100).applyCompletedWorkout();
        final aplicado = outcome.userExercise.currentWeight;

        final escolha = await _abrirEEscolher(tester, outcome: outcome);
        expect(
          escolha!.weight,
          greaterThanOrEqualTo(aplicado),
          reason:
              'nível $nivel reduziu a carga de $aplicado para '
              '${escolha.weight}',
        );
      }
    });

    testWidgets(
      'quando a evolução foi só de repetições, dá para forçar mais carga',
      (tester) async {
        // Nível 0 -> 1: sobe para 10 reps, carga intacta.
        final outcome = _exercicio(nivel: 0, peso: 100).applyCompletedWorkout();
        expect(outcome.userExercise.currentWeight, 100);
        expect(outcome.userExercise.currentReps, 10);

        final escolha = await _abrirEEscolher(
          tester,
          outcome: outcome,
          tocarEm: 'Aumentar o peso agora',
        );

        expect(escolha!.weight, 105); // +5 em lbs
        expect(escolha.reps, 8);
        expect(escolha.level, 0);
      },
    );

    testWidgets('no nível 2 não aparece opção duplicada de peso', (
      tester,
    ) async {
      final outcome = _exercicio(nivel: 2, peso: 100).applyCompletedWorkout();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(isDark: true, accent: AppColors.primary),
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed:
                          () => showProgressionSheet(context, outcome: outcome),
                      child: const Text('abrir'),
                    ),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await _assentar(tester);

      // A evolução automática já subiu a carga, então "Aumentar o peso
      // agora" seria idêntica a "Manter a evolução aplicada".
      expect(find.text('Manter a evolução aplicada'), findsOneWidget);
      expect(find.text('Aumentar o peso agora'), findsNothing);
      expect(find.text('Personalizado'), findsOneWidget);
    });

    testWidgets(
      'com o teclado aberto, o botão de aplicar continua alcançável',
      (tester) async {
        const alturaTela = 844.0;
        const alturaTeclado = 336.0; // teclado numérico do iPhone
        const dpr = 3.0;

        // Precisa ser na `view`, e não num MediaQuery dentro da árvore: o
        // modal é empurrado no Navigator, que fica ACIMA de qualquer
        // MediaQuery que o teste coloque em `home`.
        tester.view
          ..devicePixelRatio = dpr
          ..physicalSize = const Size(390 * dpr, alturaTela * dpr)
          ..viewInsets = const FakeViewPadding(bottom: alturaTeclado * dpr);
        addTearDown(tester.view.reset);

        final outcome = _exercicio(nivel: 0, peso: 100).applyCompletedWorkout();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(isDark: true, accent: AppColors.primary),
            home: Builder(
              builder:
                  (context) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed:
                            () =>
                                showProgressionSheet(context, outcome: outcome),
                        child: const Text('abrir'),
                      ),
                    ),
                  ),
            ),
          ),
        );

        await tester.tap(find.text('abrir'));
        await _assentar(tester);

        final botao = find.text('Aplicar progressão');
        expect(botao, findsOneWidget);

        // O bug: o DraggableScrollableSheet se dimensionava por fração da
        // tela e ignorava o teclado, deixando o botão atrás dele.
        final base = tester.getBottomLeft(botao).dy;
        expect(
          base,
          lessThanOrEqualTo(alturaTela - alturaTeclado),
          reason:
              'o botão termina em y=$base, atrás do teclado que começa '
              'em y=${alturaTela - alturaTeclado}',
        );
      },
    );

    testWidgets('incremento respeita a unidade (kg sobe 2,5)', (tester) async {
      final outcome =
          _exercicio(
            nivel: 2,
            peso: 100,
            unidade: 'kg',
          ).applyCompletedWorkout();

      final escolha = await _abrirEEscolher(tester, outcome: outcome);
      expect(escolha!.weight, 102.5);
    });
  });
}
