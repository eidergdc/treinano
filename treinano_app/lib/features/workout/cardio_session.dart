import 'package:flutter/foundation.dart';

/// Em que fase do ciclo a pessoa está agora.
enum CardioPhase { running, walking, done }

/// Uma sessão de corrida/caminhada em andamento.
///
/// Não guarda contador algum: a fase e o tempo restante são **derivados do
/// relógio** a partir de [startedAt]. É a mesma estratégia do descanso entre
/// séries — se o app for para segundo plano ou a tela apagar, ao voltar tudo
/// é recalculado e nada atrasa.
@immutable
class CardioSession {
  const CardioSession({
    required this.workoutExerciseId,
    required this.startedAt,
    required this.runSeconds,
    required this.walkSeconds,
    required this.totalSeconds,
    this.startsWithRun = true,
    this.warmupSeconds = 0,
    this.warmupIsRun = false,
    this.pausedSeconds = 0,
    this.pausedAt,
  });

  /// Qual exercício do treino esta sessão controla.
  final String workoutExerciseId;

  final DateTime startedAt;
  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;

  /// Qual fase abre o ciclo de intervalos.
  final bool startsWithRun;

  /// Aquecimento no começo da sessão, **dentro** de [totalSeconds]: ele não
  /// estende o treino, só reserva o início dele. Zero = sem aquecimento.
  final int warmupSeconds;

  /// Se o aquecimento é correndo. O padrão é caminhando.
  final bool warmupIsRun;

  /// Quanto tempo já foi passado em pausa (fechado).
  final int pausedSeconds;

  /// Quando a pausa atual começou, se estiver pausada.
  final DateTime? pausedAt;

  bool get isPaused => pausedAt != null;

  // A ordem das fases dentro do ciclo depende de [startsWithRun].
  int get _firstSeconds => startsWithRun ? runSeconds : walkSeconds;
  CardioPhase get _firstPhase =>
      startsWithRun ? CardioPhase.running : CardioPhase.walking;
  CardioPhase get _secondPhase =>
      startsWithRun ? CardioPhase.walking : CardioPhase.running;

  /// O que sobra para os intervalos depois do aquecimento.
  int get intervalSeconds {
    final resta = totalSeconds - warmupSeconds;
    return resta < 0 ? 0 : resta;
  }

  /// Um ciclo completo. Quando não há mais caminhada, o ciclo é todo o
  /// tempo depois do aquecimento — corrida contínua.
  int get cycleSeconds =>
      walkSeconds > 0 ? runSeconds + walkSeconds : intervalSeconds;

  /// Segundos de treino efetivo, descontando as pausas.
  int elapsed({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final bruto = reference.difference(startedAt).inSeconds;
    final emPausa =
        pausedAt == null ? 0 : reference.difference(pausedAt!).inSeconds;
    final total = bruto - pausedSeconds - emPausa;
    return total < 0 ? 0 : total;
  }

  int remainingTotal({DateTime? now}) {
    final resta = totalSeconds - elapsed(now: now);
    return resta < 0 ? 0 : resta;
  }

  bool isFinished({DateTime? now}) => remainingTotal(now: now) <= 0;

  /// Ainda está no aquecimento.
  bool isWarmup({DateTime? now}) {
    if (warmupSeconds <= 0 || isFinished(now: now)) return false;
    return elapsed(now: now) < warmupSeconds;
  }

  /// Quanto tempo já correu/caminhou nos intervalos, sem o aquecimento.
  int _intervalElapsed({DateTime? now}) {
    final decorrido = elapsed(now: now) - warmupSeconds;
    return decorrido < 0 ? 0 : decorrido;
  }

  /// Em qual ciclo (1, 2, 3...) a pessoa está. O aquecimento não conta.
  int currentCycle({DateTime? now}) {
    if (cycleSeconds <= 0) return 1;
    return _intervalElapsed(now: now) ~/ cycleSeconds + 1;
  }

  CardioPhase phase({DateTime? now}) {
    if (isFinished(now: now)) return CardioPhase.done;
    if (isWarmup(now: now)) {
      return warmupIsRun ? CardioPhase.running : CardioPhase.walking;
    }
    if (walkSeconds <= 0) return CardioPhase.running;

    final posicao = _intervalElapsed(now: now) % cycleSeconds;
    return posicao < _firstSeconds ? _firstPhase : _secondPhase;
  }

  /// Qual fase começa quando a atual acabar — `done` se a sessão terminar
  /// antes disso. É o que decide o texto do aviso de 10 segundos.
  CardioPhase nextPhase({DateTime? now}) {
    final referencia = now ?? DateTime.now();
    final falta = remainingInPhase(now: referencia);
    if (falta <= 0) return CardioPhase.done;
    if (remainingTotal(now: referencia) <= falta) return CardioPhase.done;
    return phase(now: referencia.add(Duration(seconds: falta)));
  }

  /// Quanto falta para a fase atual acabar.
  ///
  /// Nunca passa do que falta da sessão inteira: se faltam 20s de treino e
  /// a fase duraria mais 90s, o que vale são os 20s.
  int remainingInPhase({DateTime? now}) {
    final restaSessao = remainingTotal(now: now);
    if (restaSessao <= 0) return 0;

    if (isWarmup(now: now)) {
      final restaAquecimento = warmupSeconds - elapsed(now: now);
      return restaAquecimento < restaSessao ? restaAquecimento : restaSessao;
    }

    if (walkSeconds <= 0) return restaSessao;

    final posicao = _intervalElapsed(now: now) % cycleSeconds;
    final restaFase =
        posicao < _firstSeconds
            ? _firstSeconds - posicao
            : cycleSeconds - posicao;
    return restaFase < restaSessao ? restaFase : restaSessao;
  }

  /// Progresso da fase atual, de 0 a 1.
  double phaseProgress({DateTime? now}) {
    final duracao =
        isWarmup(now: now)
            ? warmupSeconds
            : (phase(now: now) == CardioPhase.running
                ? (walkSeconds <= 0 ? intervalSeconds : runSeconds)
                : walkSeconds);
    if (duracao <= 0) return 1;
    final restante = remainingInPhase(now: now);
    return ((duracao - restante) / duracao).clamp(0.0, 1.0);
  }

  /// Progresso da sessão inteira, de 0 a 1.
  double totalProgress({DateTime? now}) {
    if (totalSeconds <= 0) return 1;
    return (elapsed(now: now) / totalSeconds).clamp(0.0, 1.0);
  }

  CardioSession copyWith({
    int? pausedSeconds,
    DateTime? pausedAt,
    bool clearPausedAt = false,
  }) {
    return CardioSession(
      workoutExerciseId: workoutExerciseId,
      startedAt: startedAt,
      runSeconds: runSeconds,
      walkSeconds: walkSeconds,
      totalSeconds: totalSeconds,
      startsWithRun: startsWithRun,
      warmupSeconds: warmupSeconds,
      warmupIsRun: warmupIsRun,
      pausedSeconds: pausedSeconds ?? this.pausedSeconds,
      pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
    );
  }

  /// Pausa, fechando o período atual.
  CardioSession pause({DateTime? now}) {
    if (isPaused) return this;
    return copyWith(pausedAt: now ?? DateTime.now());
  }

  /// Retoma, acumulando o tempo parado.
  CardioSession resume({DateTime? now}) {
    final inicio = pausedAt;
    if (inicio == null) return this;
    final parado = (now ?? DateTime.now()).difference(inicio).inSeconds;
    return copyWith(
      pausedSeconds: pausedSeconds + (parado < 0 ? 0 : parado),
      clearPausedAt: true,
    );
  }

  Map<String, dynamic> toJson() => {
    'workoutExerciseId': workoutExerciseId,
    'startedAt': startedAt.toIso8601String(),
    'runSeconds': runSeconds,
    'walkSeconds': walkSeconds,
    'totalSeconds': totalSeconds,
    'startsWithRun': startsWithRun,
    'warmupSeconds': warmupSeconds,
    'warmupIsRun': warmupIsRun,
    'pausedSeconds': pausedSeconds,
    'pausedAt': pausedAt?.toIso8601String(),
  };

  static CardioSession? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final startedAt = DateTime.tryParse(json['startedAt']?.toString() ?? '');
    if (startedAt == null) return null;
    return CardioSession(
      workoutExerciseId: json['workoutExerciseId']?.toString() ?? '',
      startedAt: startedAt,
      runSeconds: (json['runSeconds'] as num?)?.toInt() ?? 180,
      walkSeconds: (json['walkSeconds'] as num?)?.toInt() ?? 120,
      totalSeconds: (json['totalSeconds'] as num?)?.toInt() ?? 1800,
      startsWithRun: json['startsWithRun'] as bool? ?? true,
      warmupSeconds: (json['warmupSeconds'] as num?)?.toInt() ?? 0,
      warmupIsRun: json['warmupIsRun'] as bool? ?? false,
      pausedSeconds: (json['pausedSeconds'] as num?)?.toInt() ?? 0,
      pausedAt: DateTime.tryParse(json['pausedAt']?.toString() ?? ''),
    );
  }
}
