import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Liga e desliga o servico em primeiro plano do Android durante o treino.
///
/// Por que isto existe: quando a tela apaga, o Android trata o app como
/// processo em cache e pode congela-lo. O timer em Dart para, e os avisos
/// ficam por conta do alarme agendado no sistema — que e inexato e pode
/// atrasar minutos no modo Doze. Para quem esta correndo com o celular no
/// bolso, um aviso de "volte a correr" atrasado nao serve para nada.
///
/// Com o servico rodando, o processo fica vivo e o timer continua contando
/// certo, entao o aviso pode ser disparado no segundo exato.
///
/// No iOS nao faz nada: la as notificacoes agendadas ja saem na hora.
class WorkoutForegroundService {
  WorkoutForegroundService._();

  static final WorkoutForegroundService instance = WorkoutForegroundService._();

  static const MethodChannel _canal = MethodChannel(
    'com.treinano.app/workout_service',
  );

  bool _ativo = false;

  /// `true` quando o servico esta rodando e, portanto, da para confiar no
  /// timer em Dart para disparar os avisos na hora certa.
  bool get ativo => _ativo;

  bool get _suportado => !kIsWeb && Platform.isAndroid;

  /// Liga o servico. Devolve `false` se o Android recusou — a partir do
  /// Android 12 nao da para iniciar um servico em primeiro plano com o app
  /// em segundo plano, e o treino pode ter comecado por uma retomada.
  Future<bool> start({required String titulo, required String texto}) async {
    if (!_suportado) return false;
    final ok = await _chamar('start', titulo: titulo, texto: texto);
    _ativo = ok;
    return ok;
  }

  /// Troca o texto da notificacao permanente, sem reiniciar o servico.
  Future<void> update({required String titulo, required String texto}) async {
    if (!_suportado || !_ativo) return;
    await _chamar('update', titulo: titulo, texto: texto);
  }

  Future<void> stop() async {
    if (!_suportado) return;
    // Nao checa `_ativo`: se o app foi reaberto depois de um fechamento
    // forcado, o servico pode estar de pe sem este objeto saber.
    await _chamar('stop');
    _ativo = false;
  }

  Future<bool> _chamar(String metodo, {String? titulo, String? texto}) async {
    try {
      final ok = await _canal.invokeMethod<bool>(metodo, {
        if (titulo != null) 'titulo': titulo,
        if (texto != null) 'texto': texto,
      });
      return ok ?? false;
    } on PlatformException catch (erro) {
      debugPrint('Servico de treino ($metodo) falhou: ${erro.message}');
      return false;
    } on MissingPluginException {
      // Acontece em teste de widget, onde nao ha lado nativo.
      return false;
    }
  }

  @visibleForTesting
  void definirAtivoParaTeste(bool valor) => _ativo = valor;
}
