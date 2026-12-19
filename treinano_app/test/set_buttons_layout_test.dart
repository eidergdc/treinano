import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/core/theme/app_colors.dart';
import 'package:treinano_app/core/theme/app_theme.dart';
import 'package:treinano_app/data/models/exercise.dart';
import 'package:treinano_app/data/models/workout.dart';
import 'package:treinano_app/features/workout/workout_exercise_tile.dart';

WorkoutExercise _exercicio({int series = 3, int reps = 10}) {
  return WorkoutExercise(
    id: 'we1',
    userExerciseId: 'ue1',
    weightUnit: 'lbs',
    exercise: const Exercise(
      id: 'ex1',
      name: 'Costas Alta',
      category: 'Costas',
    ),
    sets: List.generate(series, (_) => WorkoutSet(reps: reps, weight: 165)),
  );
}

/// Monta o cartão com a mesma moldura da tela de treino: padding de página
/// 16 de cada lado, e o AppCard com padding interno de 14.
Future<void> _montar(
  WidgetTester tester, {
  required Size tela,
  required double escalaDeFonte,
  int series = 3,
}) async {
  await tester.binding.setSurfaceSize(tela);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(isDark: true, accent: AppColors.primary),
      home: MediaQuery(
        data: MediaQueryData(
          size: tela,
          textScaler: TextScaler.linear(escalaDeFonte),
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: WorkoutExerciseTile(
              index: 0,
              workoutExercise: _exercicio(series: series),
              isCurrent: true,
              onToggleSet: (_) {},
              onSetCurrent: () {},
              onEdit: () {},
              onRemove: () {},
              onShowMedia: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Posição vertical de cada botão "Série N".
List<double> _linhasDosBotoes(WidgetTester tester, int series) {
  return [
    for (var i = 1; i <= series; i++)
      tester.getTopLeft(find.text('Série $i')).dy,
  ];
}

void main() {
  group('botões de série', () {
    // Larguras reais: iPhone SE, iPhone 15/16, iPhone 15/16 Pro Max.
    for (final largura in [375.0, 393.0, 430.0]) {
      testWidgets('as 3 séries ficam na mesma linha em ${largura.toInt()}pt', (
        tester,
      ) async {
        await _montar(tester, tela: Size(largura, 900), escalaDeFonte: 1.0);

        final linhas = _linhasDosBotoes(tester, 3);

        // O bug original: a conta da largura batia EXATAMENTE no espaço
        // disponível, sem folga, e a Série 3 caía para a linha de baixo.
        expect(
          linhas.toSet().length,
          1,
          reason:
              'as três séries deveriam estar lado a lado, mas ficaram '
              'em ${linhas.toSet().length} linhas: $linhas',
        );
      });
    }

    testWidgets('continuam em linha com a fonte no "Pequeno"', (tester) async {
      await _montar(tester, tela: const Size(393, 900), escalaDeFonte: 0.85);
      expect(_linhasDosBotoes(tester, 3).toSet().length, 1);
    });

    testWidgets('continuam em linha com a fonte no "Grande"', (tester) async {
      await _montar(tester, tela: const Size(393, 900), escalaDeFonte: 1.15);
      expect(_linhasDosBotoes(tester, 3).toSet().length, 1);
    });

    testWidgets('não estouram a largura da tela', (tester) async {
      await _montar(tester, tela: const Size(375, 900), escalaDeFonte: 1.15);
      // Sem overflow: o teste falha sozinho se houver, mas conferimos
      // também que o terceiro botão termina dentro da tela.
      final direita = tester.getBottomRight(find.text('Série 3')).dx;
      expect(direita, lessThanOrEqualTo(375));
    });

    testWidgets('mais de 3 séries quebram de 3 em 3', (tester) async {
      await _montar(
        tester,
        tela: const Size(393, 900),
        escalaDeFonte: 1.0,
        series: 5,
      );

      final linhas = _linhasDosBotoes(tester, 5);
      // 1, 2 e 3 na primeira linha; 4 e 5 na segunda.
      expect(linhas[0], linhas[1]);
      expect(linhas[1], linhas[2]);
      expect(linhas[3], greaterThan(linhas[2]));
      expect(linhas[3], linhas[4]);
    });
  });
}
