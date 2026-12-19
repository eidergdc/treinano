import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'settings_service.dart';

/// Intensidade do alerta, igual aos tres niveis do `playAlertSound` do
/// workoutStore: normal, aviso (10s) e urgente (5s / 3-2-1 / fim).
enum AlertLevel { normal, warning, urgent }

/// Som + vibracao, respeitando as preferencias do usuario.
///
/// Os arquivos em `assets/sounds/` sao bipes sintetizados com as mesmas
/// frequencias que o `Timer.jsx` do app React gerava via Web Audio API
/// (600 Hz normal, 800 Hz x2 aviso, 1000 Hz x3 urgente).
///
/// Os `.mp3` que vinham de `public/` no projeto antigo nao eram audio: eram
/// arquivos de texto com uma data URI `data:audio/mpeg;base64,...` dentro.
/// Nem o navegador nem o app nativo conseguiam tocar aquilo — por isso o
/// alerta sonoro nunca funcionou de verdade no app original.
class FeedbackService {
  FeedbackService._();

  static final FeedbackService instance = FeedbackService._();

  final AudioPlayer _player = AudioPlayer(playerId: 'treinano_alerts');

  AppSettings _settings = const AppSettings();
  bool _ready = false;

  void updateSettings(AppSettings settings) => _settings = settings;

  /// Configura a sessao de audio. Precisa rodar uma vez antes do primeiro
  /// alerta.
  ///
  /// No iOS a categoria `playback` faz o bipe tocar **mesmo com o celular
  /// no silencioso** — essencial numa academia, onde o telefone quase sempre
  /// esta no mudo. `mixWithOthers` deixa o bipe entrar por cima da musica
  /// do usuario sem interromper o que ele esta ouvindo.
  ///
  /// NAO usamos `duckOthers` (iOS) nem `gainTransientMayDuck` (Android). Os
  /// dois pedem ao sistema para abaixar o audio dos outros apps — e, como a
  /// sessao de audio fica ativa enquanto o Treinano esta em primeiro plano,
  /// a musica ficava baixa o treino inteiro, nao so durante o bipe. Era o
  /// que acontecia: sair do app devolvia o volume, voltar abaixava de novo.
  /// Sem o duck o bipe divide o audio em vez de tomar conta dele.
  Future<void> initialize() async {
    if (_ready) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.notification,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
      await _player.setReleaseMode(ReleaseMode.stop);
      _ready = true;
    } catch (error) {
      debugPrint('Não foi possível configurar a sessão de áudio: $error');
    }
  }

  Future<void> alert(AlertLevel level) async {
    await Future.wait([_playSound(level), _vibrate(level)]);
  }

  Future<void> _playSound(AlertLevel level) async {
    if (!_settings.soundEnabled) return;
    await initialize();

    final asset = switch (level) {
      AlertLevel.urgent => 'sounds/urgent.wav',
      AlertLevel.warning => 'sounds/countdown.wav',
      AlertLevel.normal => 'sounds/alert.wav',
    };
    // Volumes mais altos que o normal de proprio: sem o duck, o bipe
    // concorre com a musica do usuario em vez de abafa-la.
    final volume = switch (level) {
      AlertLevel.urgent => 1.0,
      AlertLevel.warning => 1.0,
      AlertLevel.normal => 0.85,
    };

    try {
      await _player.stop();
      await _player.setVolume(volume);
      await _player.play(AssetSource(asset));
    } catch (error) {
      debugPrint('Falha ao tocar o alerta: $error');
    }
  }

  Future<void> _vibrate(AlertLevel level) async {
    if (!_settings.vibrationEnabled) return;
    try {
      switch (level) {
        case AlertLevel.normal:
          await HapticFeedback.lightImpact();
        case AlertLevel.warning:
          await HapticFeedback.mediumImpact();
          await Future<void>.delayed(const Duration(milliseconds: 120));
          await HapticFeedback.mediumImpact();
        case AlertLevel.urgent:
          for (var i = 0; i < 3; i++) {
            await HapticFeedback.heavyImpact();
            await Future<void>.delayed(const Duration(milliseconds: 150));
          }
      }
    } catch (error) {
      debugPrint('Vibração indisponível: $error');
    }
  }

  /// Toque curto para acoes comuns (marcar serie, trocar aba).
  Future<void> tap() async {
    if (!_settings.vibrationEnabled) return;
    await HapticFeedback.selectionClick();
  }

  Future<void> success() async {
    if (!_settings.vibrationEnabled) return;
    await HapticFeedback.mediumImpact();
  }

  void dispose() => _player.dispose();
}
