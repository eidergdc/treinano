import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treinano_app/services/workout_foreground_service.dart';

/// Protege o caminho de fallback.
///
/// O serviço só existe no Android. Em todo o resto — iOS, e o host onde os
/// testes rodam — ele precisa ser inerte e, sobretudo, reportar
/// `ativo == false`: é esse valor que faz o controlador voltar a agendar os
/// avisos como alarme do sistema. Se um dia ele passar a reportar `true`
/// fora do Android, o iOS pararia de agendar e ficaria sem aviso nenhum com
/// o app em segundo plano.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const canal = MethodChannel('com.treinano.app/workout_service');
  final chamadas = <String>[];

  setUp(() {
    chamadas.clear();
    WorkoutForegroundService.instance.definirAtivoParaTeste(false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (chamada) async {
          chamadas.add(chamada.method);
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null);
  });

  test('fora do Android não chama o nativo e não se diz ativo', () async {
    final ligou = await WorkoutForegroundService.instance.start(
      titulo: 'Treino em andamento',
      texto: 'Toque para voltar ao treino.',
    );

    if (Platform.isAndroid) {
      // No Android o comportamento é o oposto, e quem cobre isso é
      // integration_test/workout_service_test.dart, que roda no aparelho.
      expect(ligou, isTrue);
      return;
    }

    expect(ligou, isFalse);
    expect(WorkoutForegroundService.instance.ativo, isFalse);
    expect(
      chamadas,
      isEmpty,
      reason: 'Não deveria haver chamada nativa fora do Android.',
    );
  });

  test('update e stop também não chamam o nativo fora do Android', () async {
    await WorkoutForegroundService.instance.update(
      titulo: 'Correndo',
      texto: '2:30 até caminhar',
    );
    await WorkoutForegroundService.instance.stop();

    if (Platform.isAndroid) return;
    expect(chamadas, isEmpty);
  });

  test('update é ignorado quando o serviço não está ativo', () async {
    // Mesmo no Android: sem serviço de pé não há notificação para atualizar,
    // e a chamada só acordaria o canal à toa.
    WorkoutForegroundService.instance.definirAtivoParaTeste(false);
    await WorkoutForegroundService.instance.update(
      titulo: 'Correndo',
      texto: '2:30',
    );
    expect(chamadas, isEmpty);
  });
}
