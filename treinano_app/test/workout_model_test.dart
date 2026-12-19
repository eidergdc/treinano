import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/core/utils/formatters.dart';
import 'package:treinano_app/data/models/firestore_utils.dart';
import 'package:treinano_app/data/models/workout.dart';
import 'package:treinano_app/data/repositories/storage_repository.dart';

void main() {
  group('Fs.toDate', () {
    test('aceita Timestamp do Firestore', () {
      final date = DateTime(2026, 2, 1, 12, 30);
      expect(Fs.toDate(Timestamp.fromDate(date)), date);
    });

    test('aceita string ISO (formato gravado pelo app React)', () {
      expect(
        Fs.toDate('2026-02-01T12:30:00.000Z')?.toUtc(),
        DateTime.utc(2026, 2, 1, 12, 30),
      );
    });

    test('aceita o formato {seconds, nanoseconds} do SDK web', () {
      final result = Fs.toDate({'seconds': 1770000000, 'nanoseconds': 0});
      expect(result, isNotNull);
    });

    test('devolve null para lixo', () {
      expect(Fs.toDate(null), isNull);
      expect(Fs.toDate('não é data'), isNull);
    });
  });

  group('WorkoutSession', () {
    test('lê um documento no formato gravado pelo React', () {
      final session = WorkoutSession.fromMap('w1', {
        'userId': 'u1',
        'startTime': Timestamp.fromDate(DateTime(2026, 2, 1, 7)),
        'duration': 2400,
        'category': 'Peito, Tríceps',
        'exercises': [
          {
            'id': 'a',
            'userExerciseId': 'ue1',
            'exerciseData': {
              'id': 'ue1',
              'weightUnit': 'kg',
              'exercise': {
                'id': 'ex1',
                'name': 'Supino reto',
                'category': 'Peito',
                'image_url': 'https://exemplo/img.jpg',
              },
            },
            'sets': [
              {'reps': 8, 'weight': 40, 'completed': true},
              {'reps': 8, 'weight': 40, 'completed': true},
              {'reps': 8, 'weight': 40, 'completed': false},
            ],
          },
        ],
      });

      expect(session.categories, ['Peito', 'Tríceps']);
      expect(session.exerciseCount, 1);
      expect(session.completedSetCount, 2);
      expect(session.totalVolume, 640);

      final exercise = session.exercises.first;
      expect(exercise.exercise.name, 'Supino reto');
      // `image_url` em snake_case ainda é lido — o React gravava `imageUrl`
      // e lia `image_url`, então as imagens nunca apareciam.
      expect(exercise.exercise.imageUrl, 'https://exemplo/img.jpg');
      expect(exercise.isFullyCompleted, isFalse);
      expect(exercise.weightUnit, 'kg');
    });

    test(
      'um exercício com todas as séries marcadas conta para o progresso',
      () {
        final session = WorkoutSession.fromMap('w1', {
          'userId': 'u1',
          'startTime': Timestamp.fromDate(DateTime(2026, 2, 1)),
          'exercises': [
            {
              'id': 'a',
              'userExerciseId': 'ue1',
              'exerciseData': {
                'exercise': {'id': 'ex1', 'name': 'Agachamento'},
              },
              'sets': [
                {'reps': 10, 'weight': 60, 'completed': true},
                {'reps': 10, 'weight': 60, 'completed': true},
              ],
            },
          ],
        });

        expect(session.exercises.first.isFullyCompleted, isTrue);
      },
    );
  });

  group('normalizeVideoUrl', () {
    test('converte watch?v= para embed', () {
      expect(
        normalizeVideoUrl('https://www.youtube.com/watch?v=abc123'),
        'https://www.youtube.com/embed/abc123',
      );
    });

    test('converte youtu.be', () {
      expect(
        normalizeVideoUrl('https://youtu.be/abc123'),
        'https://www.youtube.com/embed/abc123',
      );
    });

    test('converte shorts', () {
      expect(
        normalizeVideoUrl('https://www.youtube.com/shorts/abc123'),
        'https://www.youtube.com/embed/abc123',
      );
    });

    test('mantém uma URL já em embed', () {
      expect(
        normalizeVideoUrl('https://www.youtube.com/embed/abc123'),
        'https://www.youtube.com/embed/abc123',
      );
    });

    test('string vazia continua vazia', () {
      expect(normalizeVideoUrl('   '), '');
    });
  });

  group('Fmt', () {
    test('timer em mm:ss', () {
      expect(Fmt.timer(0), '00:00');
      expect(Fmt.timer(65), '01:05');
      expect(Fmt.timer(3599), '59:59');
    });

    test('timer vira hora depois dos 60 minutos', () {
      // Antes o cronômetro só dividia por 60 e seguia somando minutos:
      // um treino de 1h01 aparecia como "61:01".
      expect(Fmt.timer(3600), '1:00:00');
      expect(Fmt.timer(3661), '1:01:01');
      expect(Fmt.timer(4200), '1:10:00');
      expect(Fmt.timer(7325), '2:02:05');
    });

    test('duração legível', () {
      expect(Fmt.duration(45), '45s');
      expect(Fmt.duration(600), '10m');
      expect(Fmt.duration(5400), '1h 30m');
      expect(Fmt.duration(3600), '1h');
    });

    test('rótulo de minutos conta em horas acima de 60', () {
      expect(Fmt.minutes(0), '0 min');
      expect(Fmt.minutes(1800), '30 min');
      expect(Fmt.minutes(3540), '59 min');
      expect(Fmt.minutes(3600), '1h');
      expect(Fmt.minutes(4200), '1h10');
      expect(Fmt.minutes(5400), '1h30');
      expect(Fmt.minutes(7200), '2h');
      expect(Fmt.minutes(7500), '2h05');
    });

    test('tempos negativos não quebram', () {
      expect(Fmt.timer(-10), '00:00');
      expect(Fmt.duration(-10), '0s');
      expect(Fmt.minutes(-10), '0 min');
    });

    test('descanso por extenso', () {
      expect(Fmt.restTime(45), '45 segundos');
      expect(Fmt.restTime(60), '1 minuto');
      expect(Fmt.restTime(120), '2 minutos');
      expect(Fmt.restTime(90), '1 min 30s');
    });

    test('relativeDay usa o dia do calendário, não horas corridas', () {
      final now = DateTime(2026, 3, 15, 23, 50);
      // 10 minutos atrás é "Hoje" — o React usava Math.ceil sobre a
      // diferença em milissegundos e dizia "Ontem".
      expect(Fmt.relativeDay(DateTime(2026, 3, 15, 23, 40), now: now), 'Hoje');
      expect(Fmt.relativeDay(DateTime(2026, 3, 14, 1), now: now), 'Ontem');
      expect(Fmt.relativeDay(DateTime(2026, 3, 12), now: now), '3 dias atrás');
    });

    test('peso sem casa decimal quando é inteiro', () {
      expect(Fmt.weight(40), '40');
      expect(Fmt.weight(42.5), '42.5');
    });
  });
}
