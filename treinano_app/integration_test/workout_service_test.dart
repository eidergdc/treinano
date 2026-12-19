import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:treinano_app/services/workout_foreground_service.dart';

/// Roda no aparelho, dentro do processo do app.
///
/// Existe porque o servico e declarado `exported="false"`, entao nao da para
/// aciona-lo pelo adb — e porque o risco real dele esta no runtime, nao na
/// compilacao: desde o Android 14 um `startForeground` com tipo mal
/// declarado derruba o app com SecurityException. Um teste de unidade nao
/// pegaria isso; este pega.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('serviço em primeiro plano', () {
    tearDown(() async {
      await WorkoutForegroundService.instance.stop();
    });

    testWidgets('liga sem derrubar o app e se marca como ativo', (_) async {
      if (!Platform.isAndroid) {
        markTestSkipped('Só existe no Android.');
        return;
      }

      final ligou = await WorkoutForegroundService.instance.start(
        titulo: 'Treino em andamento',
        texto: 'Toque para voltar ao treino.',
      );

      expect(
        ligou,
        isTrue,
        reason:
            'O Android recusou o serviço. Verifique a permissão '
            'FOREGROUND_SERVICE_SPECIAL_USE e o foregroundServiceType no '
            'AndroidManifest.',
      );
      expect(WorkoutForegroundService.instance.ativo, isTrue);
    });

    testWidgets('trocar o texto não derruba nem desliga', (_) async {
      if (!Platform.isAndroid) {
        markTestSkipped('Só existe no Android.');
        return;
      }

      await WorkoutForegroundService.instance.start(
        titulo: 'Treino em andamento',
        texto: 'Toque para voltar ao treino.',
      );
      await WorkoutForegroundService.instance.update(
        titulo: 'Correndo',
        texto: '2:30 até caminhar',
      );

      expect(WorkoutForegroundService.instance.ativo, isTrue);
    });

    testWidgets('desligar deixa o serviço inativo', (_) async {
      if (!Platform.isAndroid) {
        markTestSkipped('Só existe no Android.');
        return;
      }

      await WorkoutForegroundService.instance.start(
        titulo: 'Treino em andamento',
        texto: 'Toque para voltar ao treino.',
      );
      await WorkoutForegroundService.instance.stop();

      expect(WorkoutForegroundService.instance.ativo, isFalse);
    });
  });
}
