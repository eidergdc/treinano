import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notificacoes locais nativas.
///
/// Esta e a peca que o app React nao conseguia ter: dentro do WebView do
/// Capacitor, o `setInterval` do timer de descanso era congelado assim que o
/// app ia para segundo plano, e o `ServiceWorkerManager` nunca rodava. Aqui a
/// notificacao e **agendada no sistema operacional** no instante em que o
/// descanso comeca, entao ela toca na hora certa mesmo com o app fechado.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _permissionGranted = false;

  bool get permissionGranted => _permissionGranted;

  // Ids fixos para conseguir cancelar/substituir o agendamento anterior.
  static const int _restDoneId = 1001;
  static const int _restWarningId = 1002;
  static const int _cardioId = 1003;
  static const int _cardioWarningId = 1004;

  static const AndroidNotificationChannel _restChannel =
      AndroidNotificationChannel(
        'treinano_rest',
        'Descanso',
        description: 'Avisa quando o tempo de descanso termina.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

  Future<void> initialize() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    try {
      // Usa o fuso do dispositivo para o agendamento ficar correto.
      tz.setLocalLocation(tz.local);
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: darwin),
    );

    if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_restChannel);
    }

    _initialized = true;
  }

  /// Garante que a permissao foi pedida antes de agendar qualquer coisa.
  ///
  /// Sem isto, `scheduleRestAlerts` saia silenciosamente no `return` logo
  /// abaixo: o iOS nunca mostrava o pedido de permissao, `_permissionGranted`
  /// ficava `false` para sempre, e nenhuma notificacao era agendada. A unica
  /// forma de destravar era ir em Configuracoes e alternar o botao de
  /// notificacoes — ou seja, na pratica nao funcionava para ninguem.
  Future<bool> ensurePermission() async {
    if (_permissionGranted) return true;
    return requestPermission();
  }

  /// Pede permissao. Seguro de chamar varias vezes: depois da primeira
  /// resposta o sistema devolve o status atual sem mostrar o alerta de novo.
  Future<bool> requestPermission() async {
    await initialize();

    if (Platform.isIOS) {
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      _permissionGranted = granted ?? false;
    } else if (Platform.isAndroid) {
      final android =
          _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
      final granted = await android?.requestNotificationsPermission();
      _permissionGranted = granted ?? false;
    }
    return _permissionGranted;
  }

  NotificationDetails get _restDetails => NotificationDetails(
    android: AndroidNotificationDetails(
      _restChannel.id,
      _restChannel.name,
      channelDescription: _restChannel.description,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      ticker: 'Treinano',
    ),
    iOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: false,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    ),
  );

  // Os textos ficam nestes helpers porque cada aviso tem dois caminhos:
  // agendado no sistema (quando o app pode ser congelado) e disparado na
  // hora pelo timer (quando o servico em primeiro plano mantem o app vivo).
  // Separar evita que os dois caminhos digam coisas diferentes.

  ({String title, String body}) _restWarningText({
    required bool isExerciseRest,
  }) => (
    title: '⏰ Faltam 10 segundos',
    body:
        isExerciseRest
            ? 'Prepare-se para o próximo exercício.'
            : 'Prepare-se para a próxima série.',
  );

  ({String title, String body}) _restDoneText({required bool isExerciseRest}) =>
      (
        title: isExerciseRest ? '🎯 Próximo exercício!' : '💪 Próxima série!',
        body: 'Descanso terminado. Bora!',
      );

  /// Agenda os avisos do descanso: um a 10 segundos do fim e outro no fim.
  ///
  /// [seconds] e a duracao total do descanso a partir de agora.
  Future<void> scheduleRestAlerts({
    required int seconds,
    required bool isExerciseRest,
  }) async {
    await initialize();
    await cancelRestAlerts();

    if (seconds <= 0) return;
    if (!await ensurePermission()) return;

    final now = tz.TZDateTime.now(tz.local);

    if (seconds > 12) {
      final texto = _restWarningText(isExerciseRest: isExerciseRest);
      await _schedule(
        id: _restWarningId,
        when: now.add(Duration(seconds: seconds - 10)),
        title: texto.title,
        body: texto.body,
      );
    }

    final fim = _restDoneText(isExerciseRest: isExerciseRest);
    await _schedule(
      id: _restDoneId,
      when: now.add(Duration(seconds: seconds)),
      title: fim.title,
      body: fim.body,
    );
  }

  /// Mostra agora o aviso de 10 segundos do descanso.
  Future<void> showRestWarningNow({required bool isExerciseRest}) => _showNow(
    _restWarningId,
    _restWarningText(isExerciseRest: isExerciseRest),
  );

  /// Mostra agora o aviso de fim do descanso.
  Future<void> showRestDoneNow({required bool isExerciseRest}) =>
      _showNow(_restDoneId, _restDoneText(isExerciseRest: isExerciseRest));

  Future<void> _schedule({
    required int id,
    required tz.TZDateTime when,
    required String title,
    required String body,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        when,
        _restDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (error) {
      // Permissao de alarme exato negada no Android 13+, por exemplo.
      // O timer na tela continua funcionando normalmente.
      debugPrint('Não foi possível agendar a notificação: $error');
    }
  }

  ({String title, String body}) _cardioWarningText({
    required bool toRun,
    required bool lastPhase,
    required bool leavingWarmup,
  }) => (
    title:
        lastPhase
            ? '⏱️ 10 segundos para o fim'
            : leavingWarmup
            ? '⏱️ 10s para acabar o aquecimento'
            : (toRun ? '⏱️ 10s para voltar a correr' : '⏱️ 10s para caminhar'),
    body:
        lastPhase
            ? 'Último esforço!'
            : leavingWarmup
            ? (toRun ? 'Prepare-se para acelerar.' : 'Já vai começar.')
            : (toRun ? 'Prepare-se para acelerar.' : 'Pode começar a aliviar.'),
  );

  ({String title, String body}) _cardioChangeText({
    required bool toRun,
    required bool lastPhase,
    required bool leavingWarmup,
  }) => (
    title:
        lastPhase
            ? '🏁 Treino de corrida concluído!'
            : leavingWarmup
            ? (toRun ? '🏃 Aquecimento feito. Bora!' : '🚶 Aquecimento feito')
            : (toRun ? '🏃 Hora de correr!' : '🚶 Pode caminhar'),
    body:
        lastPhase
            ? 'Mandou bem. Finalize o treino no app.'
            : leavingWarmup
            ? 'Começaram os intervalos.'
            : (toRun ? 'Acelera, o descanso acabou.' : 'Respira e recupera.'),
  );

  /// Avisa a proxima troca de fase da corrida.
  ///
  /// Sem isto o aviso de "volte a correr" so existiria com o app aberto na
  /// tela — e ninguem corre olhando para o celular.
  Future<void> scheduleCardioAlert({
    required int seconds,
    required bool toRun,
    required bool lastPhase,
    bool leavingWarmup = false,
  }) async {
    await initialize();
    await cancelCardioAlerts();

    if (seconds <= 0) return;
    if (!await ensurePermission()) return;

    final agora = tz.TZDateTime.now(tz.local);

    // Aviso 10 segundos antes, para dar tempo de se preparar — sem ele a
    // troca de fase pega de surpresa quem esta correndo.
    if (seconds > 12) {
      final aviso = _cardioWarningText(
        toRun: toRun,
        lastPhase: lastPhase,
        leavingWarmup: leavingWarmup,
      );
      await _schedule(
        id: _cardioWarningId,
        when: agora.add(Duration(seconds: seconds - 10)),
        title: aviso.title,
        body: aviso.body,
      );
    }

    final troca = _cardioChangeText(
      toRun: toRun,
      lastPhase: lastPhase,
      leavingWarmup: leavingWarmup,
    );
    await _schedule(
      id: _cardioId,
      when: agora.add(Duration(seconds: seconds)),
      title: troca.title,
      body: troca.body,
    );
  }

  /// Mostra agora o aviso de 10 segundos da corrida.
  Future<void> showCardioWarningNow({
    required bool toRun,
    required bool lastPhase,
    bool leavingWarmup = false,
  }) => _showNow(
    _cardioWarningId,
    _cardioWarningText(
      toRun: toRun,
      lastPhase: lastPhase,
      leavingWarmup: leavingWarmup,
    ),
  );

  /// Mostra agora o aviso de troca de fase da corrida.
  Future<void> showCardioChangeNow({
    required bool toRun,
    required bool lastPhase,
    bool leavingWarmup = false,
  }) => _showNow(
    _cardioId,
    _cardioChangeText(
      toRun: toRun,
      lastPhase: lastPhase,
      leavingWarmup: leavingWarmup,
    ),
  );

  /// Mostra o aviso imediatamente, no lugar do agendamento.
  ///
  /// Cancela antes o agendamento pendente de **mesmo id**: sem isso o alarme
  /// do sistema dispararia logo depois e a pessoa receberia o aviso duas
  /// vezes. Reaproveitar o id tambem garante que, se o alarme ganhar a
  /// corrida por milissegundos, um substitui o outro em vez de empilhar.
  Future<void> _showNow(int id, ({String title, String body}) texto) async {
    await initialize();
    if (!await ensurePermission()) return;
    try {
      await _plugin.cancel(id);
      await _plugin.show(id, texto.title, texto.body, _restDetails);
    } catch (erro) {
      debugPrint('Não foi possível mostrar a notificação: $erro');
    }
  }

  Future<void> cancelCardioAlerts() async {
    if (!_initialized) return;
    await _plugin.cancel(_cardioId);
    await _plugin.cancel(_cardioWarningId);
  }

  /// Dispara uma notificacao de teste daqui a [seconds] segundos, para
  /// conferir nos ajustes sem precisar fazer um treino inteiro.
  /// Devolve `false` se a permissao foi negada.
  Future<bool> sendTestNotification({int seconds = 5}) async {
    if (!await ensurePermission()) return false;
    await _schedule(
      id: _restDoneId,
      when: tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds)),
      title: '💪 Teste do Treinano',
      body: 'Se você está vendo isso, os avisos de descanso vão funcionar.',
    );
    return true;
  }

  Future<void> cancelRestAlerts() async {
    if (!_initialized) return;
    await _plugin.cancel(_restWarningId);
    await _plugin.cancel(_restDoneId);
  }

  Future<void> cancelAll() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
  }
}
