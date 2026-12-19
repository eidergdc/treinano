import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/exercise.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../../services/feedback_service.dart';
import '../../services/notification_service.dart';
import '../../services/workout_foreground_service.dart';
import 'cardio_session.dart';

/// Estado do cronometro de descanso.
///
/// Guarda o **instante de termino** em vez de um contador decrescente: se o
/// app for para segundo plano, ao voltar o tempo restante e recalculado
/// contra o relogio do sistema, sem acumular atraso. Era exatamente o que o
/// `BackgroundTimer` do React tentava fazer, mas ele pausava o `setInterval`
/// no `visibilitychange` e o WebView suspendia o timer de qualquer forma.
@immutable
class RestTimer {
  const RestTimer({
    required this.endsAt,
    required this.totalSeconds,
    required this.isExerciseRest,
  });

  final DateTime endsAt;
  final int totalSeconds;

  /// `true` = descanso entre exercicios; `false` = entre series.
  final bool isExerciseRest;

  int get remainingSeconds {
    final diff = endsAt.difference(DateTime.now()).inMilliseconds;
    return diff <= 0 ? 0 : (diff / 1000).ceil();
  }

  double get progress {
    if (totalSeconds <= 0) return 1;
    return ((totalSeconds - remainingSeconds) / totalSeconds).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
    'endsAt': endsAt.toIso8601String(),
    'totalSeconds': totalSeconds,
    'isExerciseRest': isExerciseRest,
  };

  static RestTimer? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final endsAt = DateTime.tryParse(json['endsAt']?.toString() ?? '');
    if (endsAt == null) return null;
    return RestTimer(
      endsAt: endsAt,
      totalSeconds: (json['totalSeconds'] as num?)?.toInt() ?? 0,
      isExerciseRest: json['isExerciseRest'] == true,
    );
  }
}

/// O treino em andamento.
@immutable
class ActiveWorkout {
  const ActiveWorkout({
    required this.id,
    required this.startTime,
    required this.groups,
    this.exercises = const [],
    this.currentExerciseIndex = 0,
    this.rest,
    this.cardio,
    this.notes = '',
    this.saving = false,
  });

  final String id;
  final DateTime startTime;
  final List<String> groups;
  final List<WorkoutExercise> exercises;
  final int currentExerciseIndex;
  final RestTimer? rest;

  /// A corrida em andamento, se houver.
  final CardioSession? cardio;
  final String notes;
  final bool saving;

  int get elapsedSeconds => DateTime.now().difference(startTime).inSeconds;

  bool get hasAnyCompletedSet => exercises.any((e) => e.isStarted);

  int get totalSets => exercises.fold(0, (acc, e) => acc + e.totalSets);
  int get completedSets => exercises.fold(0, (acc, e) => acc + e.completedSets);

  String get categoryLabel => groups.join(', ');

  ActiveWorkout copyWith({
    List<WorkoutExercise>? exercises,
    int? currentExerciseIndex,
    RestTimer? rest,
    bool clearRest = false,
    CardioSession? cardio,
    bool clearCardio = false,
    String? notes,
    bool? saving,
  }) {
    return ActiveWorkout(
      id: id,
      startTime: startTime,
      groups: groups,
      exercises: exercises ?? this.exercises,
      currentExerciseIndex: currentExerciseIndex ?? this.currentExerciseIndex,
      rest: clearRest ? null : (rest ?? this.rest),
      cardio: clearCardio ? null : (cardio ?? this.cardio),
      notes: notes ?? this.notes,
      saving: saving ?? this.saving,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'startTime': startTime.toIso8601String(),
    'groups': groups,
    'currentExerciseIndex': currentExerciseIndex,
    'notes': notes,
    'rest': rest?.toJson(),
    'cardio': cardio?.toJson(),
    'exercises':
        exercises
            .map(
              (e) => {
                'id': e.id,
                'userExerciseId': e.userExerciseId,
                'weightUnit': e.weightUnit,
                'runSeconds': e.runSeconds,
                'walkSeconds': e.walkSeconds,
                'totalSeconds': e.totalSeconds,
                'cardioDoneSeconds': e.cardioDoneSeconds,
                'exercise': e.exercise.toEmbeddedMap(),
                'sets': e.sets.map((s) => s.toMap()).toList(),
              },
            )
            .toList(),
  };

  static ActiveWorkout? fromJson(Map<String, dynamic> json) {
    final startTime = DateTime.tryParse(json['startTime']?.toString() ?? '');
    if (startTime == null) return null;

    return ActiveWorkout(
      id: json['id']?.toString() ?? '',
      startTime: startTime,
      groups:
          (json['groups'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      currentExerciseIndex:
          (json['currentExerciseIndex'] as num?)?.toInt() ?? 0,
      notes: json['notes']?.toString() ?? '',
      rest: RestTimer.fromJson(
        json['rest'] == null
            ? null
            : Map<String, dynamic>.from(json['rest'] as Map),
      ),
      cardio: CardioSession.fromJson(
        json['cardio'] == null
            ? null
            : Map<String, dynamic>.from(json['cardio'] as Map),
      ),
      exercises:
          ((json['exercises'] as List?) ?? const []).whereType<Map>().map((
            raw,
          ) {
            final map = Map<String, dynamic>.from(raw);
            final exerciseMap = Map<String, dynamic>.from(
              map['exercise'] as Map? ?? {},
            );
            return WorkoutExercise(
              id: map['id']?.toString() ?? '',
              userExerciseId: map['userExerciseId']?.toString() ?? '',
              weightUnit: map['weightUnit']?.toString() ?? 'lbs',
              runSeconds: (map['runSeconds'] as num?)?.toInt() ?? 0,
              walkSeconds: (map['walkSeconds'] as num?)?.toInt() ?? 0,
              totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 0,
              cardioDoneSeconds:
                  (map['cardioDoneSeconds'] as num?)?.toInt() ?? 0,
              exercise: Exercise.fromMap(
                exerciseMap['id']?.toString() ?? '',
                exerciseMap,
              ),
              sets:
                  ((map['sets'] as List?) ?? const [])
                      .whereType<Map>()
                      .map(
                        (s) => WorkoutSet.fromMap(Map<String, dynamic>.from(s)),
                      )
                      .toList(),
            );
          }).toList(),
    );
  }
}

/// Resultado de finalizar um treino.
class FinishWorkoutResult {
  const FinishWorkoutResult({
    required this.workoutId,
    required this.progressions,
  });

  final String workoutId;

  /// Exercicios que fecharam os 10 treinos e merecem o modal de progressao.
  final List<ProgressionOutcome> progressions;
}

class ActiveWorkoutController extends StateNotifier<ActiveWorkout?>
    with WidgetsBindingObserver {
  ActiveWorkoutController(this._ref) : super(null) {
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  final Ref _ref;
  Timer? _ticker;

  /// Marcas de tempo ja anunciadas, para nao repetir o alerta no mesmo
  /// segundo quando o tick roda duas vezes.
  final Set<int> _firedAlerts = <int>{};

  /// Ultima fase anunciada da corrida, para avisar so na troca.
  CardioPhase? _lastCardioPhase;

  /// Se a ultima fase anunciada era o aquecimento. Guardado junto porque
  /// aquecer caminhando e depois caminhar nos intervalos sao a mesma
  /// [CardioPhase], mas fases diferentes para quem esta treinando.
  bool? _lastCardioWarmup;

  /// Marcas ja apitadas dentro da fase atual da corrida. Separado do
  /// descanso para um nao apagar os avisos do outro.
  final Set<int> _firedCardioAlerts = <int>{};

  static const _storageKey = 'treinano.activeWorkout';

  SharedPreferences get _prefs => _ref.read(sharedPreferencesProvider);

  // ------------------------------------------------------------------
  // Ciclo de vida
  // ------------------------------------------------------------------

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (this.state == null) return;
    // Recalcula imediatamente contra o relogio do sistema.
    _tick();
    _ensureTicker();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  /// Retoma um treino que ficou aberto quando o app foi encerrado.
  void _restore() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null) return;
    try {
      final restored = ActiveWorkout.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (restored == null) return;

      // Treinos de mais de 12 horas sao descartados.
      if (DateTime.now().difference(restored.startTime).inHours >= 12) {
        _prefs.remove(_storageKey);
        return;
      }

      state = restored.copyWith(
        clearRest: (restored.rest?.remainingSeconds ?? 0) <= 0,
      );
      _ensureTicker();
      // O treino voltou, entao o servico precisa voltar junto — senao o
      // app seria congelado de novo na primeira vez que a tela apagar.
      unawaited(_ligarServicoDeTreino());
    } catch (error) {
      debugPrint('Não foi possível retomar o treino salvo: $error');
      _prefs.remove(_storageKey);
    }
  }

  void _persist() {
    final current = state;
    if (current == null) {
      _prefs.remove(_storageKey);
      return;
    }
    _prefs.setString(_storageKey, jsonEncode(current.toJson()));
  }

  /// `true` quando quem dispara os avisos e o timer deste controlador, e
  /// nao o alarme agendado no sistema.
  ///
  /// So acontece no Android, com o servico em primeiro plano de pe: ai o
  /// processo nao e congelado, o timer continua contando com a tela
  /// apagada, e o aviso sai no segundo certo em vez de depender de um
  /// alarme inexato que o Doze pode atrasar.
  ///
  /// Quando e `true`, nada e agendado no sistema — senao o alarme antigo
  /// poderia disparar no mesmo instante e a pessoa receberia o aviso duas
  /// vezes.
  bool get _avisaPeloTimer => WorkoutForegroundService.instance.ativo;

  void _ensureTicker() {
    _ticker?.cancel();
    if (state == null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  /// Um tick por segundo: reemite o estado para a UI redesenhar o
  /// cronometro e dispara os alertas do descanso.
  void _tick() {
    final current = state;
    if (current == null) {
      _ticker?.cancel();
      return;
    }

    // A corrida tem o proprio ciclo de avisos.
    if (current.cardio != null) _tickCardio(current);

    final rest = current.rest;
    if (rest == null) {
      // Reemite para atualizar o cronometro do treino.
      state = current.copyWith();
      return;
    }

    final remaining = rest.remainingSeconds;

    if (remaining <= 0) {
      _firedAlerts.clear();
      state = current.copyWith(clearRest: true);
      _persist();
      FeedbackService.instance.alert(AlertLevel.urgent);
      if (_avisaPeloTimer) {
        unawaited(
          NotificationService.instance.showRestDoneNow(
            isExerciseRest: rest.isExerciseRest,
          ),
        );
      }
      return;
    }

    if (!_firedAlerts.contains(remaining)) {
      _firedAlerts.add(remaining);
      if (remaining == 10) {
        FeedbackService.instance.alert(AlertLevel.warning);
        if (_avisaPeloTimer) {
          unawaited(
            NotificationService.instance.showRestWarningNow(
              isExerciseRest: rest.isExerciseRest,
            ),
          );
        }
      } else if (remaining == 5 || remaining <= 3) {
        FeedbackService.instance.alert(AlertLevel.urgent);
      }
    }

    state = current.copyWith();
  }

  // ------------------------------------------------------------------
  // Treino
  // ------------------------------------------------------------------

  void start(List<String> groups) {
    if (groups.isEmpty) return;
    _firedAlerts.clear();
    state = ActiveWorkout(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      startTime: DateTime.now(),
      groups: List.unmodifiable(groups),
    );
    _persist();
    _ensureTicker();

    // Prepara som e notificacao agora, no inicio do treino, e nao no meio
    // do primeiro descanso — pedir permissao enquanto a pessoa esta
    // contando o tempo da serie seria pessimo.
    unawaited(FeedbackService.instance.initialize());
    if (_ref.read(settingsProvider).notificationsEnabled) {
      unawaited(NotificationService.instance.ensurePermission());
    }
    unawaited(_ligarServicoDeTreino());
  }

  /// Liga o servico em primeiro plano (so Android).
  ///
  /// E o que impede o Android de congelar o processo com a tela apagada.
  /// Se o sistema recusar, `ativo` fica `false` e os avisos voltam a ser
  /// agendados como alarme — menos preciso, mas melhor do que nada.
  Future<void> _ligarServicoDeTreino() async {
    await WorkoutForegroundService.instance.start(
      titulo: 'Treino em andamento',
      texto: 'Toque para voltar ao treino.',
    );
  }

  void cancel() {
    _ticker?.cancel();
    _firedAlerts.clear();
    _lastCardioPhase = null;
    _lastCardioWarmup = null;
    NotificationService.instance.cancelRestAlerts();
    NotificationService.instance.cancelCardioAlerts();
    unawaited(WorkoutForegroundService.instance.stop());
    state = null;
    _prefs.remove(_storageKey);
  }

  void addExercise(UserExercise userExercise) {
    final current = state;
    if (current == null) return;
    if (current.exercises.any((e) => e.userExerciseId == userExercise.id)) {
      return;
    }

    state = current.copyWith(
      exercises: [
        ...current.exercises,
        WorkoutExercise.fromUserExercise(
          userExercise,
          id: '${userExercise.id}-${DateTime.now().microsecondsSinceEpoch}',
        ),
      ],
    );
    _persist();
  }

  void addExercises(Iterable<UserExercise> list) {
    for (final item in list) {
      addExercise(item);
    }
  }

  void removeExercise(int index) {
    final current = state;
    if (current == null) return;
    if (index < 0 || index >= current.exercises.length) return;

    final exercises = [...current.exercises]..removeAt(index);
    state = current.copyWith(
      exercises: exercises,
      currentExerciseIndex: current.currentExerciseIndex.clamp(
        0,
        exercises.isEmpty ? 0 : exercises.length - 1,
      ),
    );
    _persist();
  }

  /// Reordena a lista de exercicios do treino.
  ///
  /// No React `reorderExercises` era desestruturado da store mas nunca
  /// existiu — arrastar um exercicio nao fazia nada.
  void reorderExercises(int oldIndex, int newIndex) {
    final current = state;
    if (current == null) return;

    final exercises = [...current.exercises];
    if (oldIndex < 0 || oldIndex >= exercises.length) return;

    final target = newIndex.clamp(0, exercises.length - 1);

    final moved = exercises.removeAt(oldIndex);
    exercises.insert(target, moved);

    // Mantem o "exercicio atual" apontando para o mesmo exercicio.
    var currentIndex = current.currentExerciseIndex;
    if (currentIndex == oldIndex) {
      currentIndex = target;
    } else if (oldIndex < currentIndex && target >= currentIndex) {
      currentIndex -= 1;
    } else if (oldIndex > currentIndex && target <= currentIndex) {
      currentIndex += 1;
    }

    state = current.copyWith(
      exercises: exercises,
      currentExerciseIndex: currentIndex.clamp(0, exercises.length - 1),
    );
    _persist();
  }

  void setCurrentExercise(int index) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(currentExerciseIndex: index);
    _persist();
  }

  void setNotes(String notes) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(notes: notes);
    _persist();
  }

  /// Ajusta peso / reps / numero de series de um exercicio do treino.
  void editExercise(
    int index, {
    required double weight,
    required int reps,
    required int sets,
  }) {
    final current = state;
    if (current == null) return;
    if (index < 0 || index >= current.exercises.length) return;

    final target = current.exercises[index];
    final desired = sets.clamp(1, 20);

    final updated = <WorkoutSet>[];
    for (var i = 0; i < desired; i++) {
      final completed = i < target.sets.length && target.sets[i].completed;
      updated.add(WorkoutSet(reps: reps, weight: weight, completed: completed));
    }

    final exercises = [...current.exercises];
    exercises[index] = target.copyWith(sets: updated);
    state = current.copyWith(exercises: exercises);
    _persist();
  }

  /// Ajusta os tempos da corrida dentro do treino.
  void editCardio(
    int index, {
    required int runSeconds,
    required int walkSeconds,
    required int totalSeconds,
    required bool startsWithRun,
    required int warmupSeconds,
    required bool warmupIsRun,
  }) {
    final current = state;
    if (current == null) return;
    if (index < 0 || index >= current.exercises.length) return;

    final exercises = [...current.exercises];
    exercises[index] = exercises[index].copyWith(
      runSeconds: runSeconds,
      walkSeconds: walkSeconds,
      totalSeconds: totalSeconds,
      startsWithRun: startsWithRun,
      warmupSeconds: warmupSeconds,
      warmupIsRun: warmupIsRun,
    );
    state = current.copyWith(exercises: exercises);
    _persist();
  }

  /// Marca (ou desmarca) uma serie. Marcar a ultima serie pendente de um
  /// exercicio inicia o descanso mais longo, entre exercicios.
  void toggleSet(int exerciseIndex, int setIndex) {
    final current = state;
    if (current == null) return;
    if (exerciseIndex < 0 || exerciseIndex >= current.exercises.length) return;

    final target = current.exercises[exerciseIndex];
    if (setIndex < 0 || setIndex >= target.sets.length) return;

    final wasCompleted = target.sets[setIndex].completed;

    final sets = [...target.sets];
    sets[setIndex] = sets[setIndex].copyWith(completed: !wasCompleted);

    final exercises = [...current.exercises];
    exercises[exerciseIndex] = target.copyWith(sets: sets);

    final allDone = sets.every((s) => s.completed);
    var nextIndex = current.currentExerciseIndex;
    if (!wasCompleted && allDone && exerciseIndex < exercises.length - 1) {
      nextIndex = exerciseIndex + 1;
    }

    state = current.copyWith(
      exercises: exercises,
      currentExerciseIndex: nextIndex,
    );
    _persist();

    if (wasCompleted) return; // Desmarcar nao inicia descanso.

    FeedbackService.instance.tap();
    startRest(isExerciseRest: allDone);
  }

  // ------------------------------------------------------------------
  // Descanso
  // ------------------------------------------------------------------

  void startRest({required bool isExerciseRest}) {
    final current = state;
    if (current == null) return;

    final times = _ref.read(restTimesProvider);
    final seconds = isExerciseRest ? times.betweenExercises : times.betweenSets;
    if (seconds <= 0) return;

    _firedAlerts.clear();
    state = current.copyWith(
      rest: RestTimer(
        endsAt: DateTime.now().add(Duration(seconds: seconds)),
        totalSeconds: seconds,
        isExerciseRest: isExerciseRest,
      ),
    );
    _persist();
    _ensureTicker();

    if (_ref.read(settingsProvider).notificationsEnabled && !_avisaPeloTimer) {
      NotificationService.instance.scheduleRestAlerts(
        seconds: seconds,
        isExerciseRest: isExerciseRest,
      );
    }
  }

  void stopRest() {
    final current = state;
    if (current == null || current.rest == null) return;
    _firedAlerts.clear();
    NotificationService.instance.cancelRestAlerts();
    state = current.copyWith(clearRest: true);
    _persist();
  }

  /// Soma (ou subtrai) segundos ao descanso em andamento.
  void adjustRest(int seconds) {
    final current = state;
    final rest = current?.rest;
    if (current == null || rest == null) return;

    final newEnd = rest.endsAt.add(Duration(seconds: seconds));
    if (newEnd.isBefore(DateTime.now())) {
      stopRest();
      return;
    }

    _firedAlerts.clear();
    final total = (rest.totalSeconds + seconds).clamp(1, 3600);
    state = current.copyWith(
      rest: RestTimer(
        endsAt: newEnd,
        totalSeconds: total,
        isExerciseRest: rest.isExerciseRest,
      ),
    );
    _persist();

    if (_ref.read(settingsProvider).notificationsEnabled && !_avisaPeloTimer) {
      NotificationService.instance.scheduleRestAlerts(
        seconds: newEnd.difference(DateTime.now()).inSeconds,
        isExerciseRest: rest.isExerciseRest,
      );
    }
  }

  // ------------------------------------------------------------------
  // Corrida / caminhada
  // ------------------------------------------------------------------

  /// Comeca a sessao de corrida do exercicio em [index].
  void startCardio(int index) {
    final current = state;
    if (current == null) return;
    if (index < 0 || index >= current.exercises.length) return;

    final exercise = current.exercises[index];
    if (!exercise.isCardio || exercise.totalSeconds <= 0) return;

    final sessao = CardioSession(
      workoutExerciseId: exercise.id,
      startedAt: DateTime.now(),
      runSeconds: exercise.runSeconds,
      walkSeconds: exercise.walkSeconds,
      totalSeconds: exercise.totalSeconds,
      startsWithRun: exercise.startsWithRun,
      warmupSeconds: exercise.warmupSeconds,
      warmupIsRun: exercise.warmupIsRun,
    );

    _firedCardioAlerts.clear();
    // A sessao sabe em que fase ela abre (aquecimento incluido); perguntar
    // a ela evita reproduzir essa regra aqui.
    _lastCardioPhase = sessao.phase();
    _lastCardioWarmup = sessao.isWarmup();
    state = current.copyWith(
      currentExerciseIndex: index,
      clearRest: true,
      cardio: sessao,
    );
    _persist();
    _ensureTicker();

    FeedbackService.instance.alert(AlertLevel.urgent);
    _scheduleCardioNotification();
  }

  void pauseCardio() {
    final current = state;
    final cardio = current?.cardio;
    if (current == null || cardio == null || cardio.isPaused) return;

    state = current.copyWith(cardio: cardio.pause());
    _persist();
    NotificationService.instance.cancelCardioAlerts();
  }

  void resumeCardio() {
    final current = state;
    final cardio = current?.cardio;
    if (current == null || cardio == null || !cardio.isPaused) return;

    state = current.copyWith(cardio: cardio.resume());
    _persist();
    _scheduleCardioNotification();
  }

  /// Encerra a corrida, guardando quanto foi efetivamente percorrido.
  void stopCardio() {
    final current = state;
    final cardio = current?.cardio;
    if (current == null || cardio == null) return;

    final feitos = cardio.elapsed();
    final exercises = [
      for (final e in current.exercises)
        if (e.id == cardio.workoutExerciseId)
          e.copyWith(
            cardioDoneSeconds:
                feitos > e.cardioDoneSeconds ? feitos : e.cardioDoneSeconds,
          )
        else
          e,
    ];

    _lastCardioPhase = null;
    _lastCardioWarmup = null;
    _firedCardioAlerts.clear();
    state = current.copyWith(exercises: exercises, clearCardio: true);
    _persist();
    NotificationService.instance.cancelCardioAlerts();
  }

  /// Avisos a cada troca de fase e no fim da sessao.
  void _tickCardio(ActiveWorkout current) {
    final cardio = current.cardio!;
    if (cardio.isPaused) return;

    if (cardio.isFinished()) {
      FeedbackService.instance.alert(AlertLevel.urgent);
      if (_avisaPeloTimer && _ref.read(settingsProvider).notificationsEnabled) {
        unawaited(
          NotificationService.instance.showCardioChangeNow(
            toRun: false,
            lastPhase: true,
          ),
        );
      }
      stopCardio();
      return;
    }

    final phase = cardio.phase();
    final warmup = cardio.isWarmup();
    // O aquecimento conta como uma fase a parte: sair dele tem de avisar
    // mesmo quando a fase seguinte e do mesmo tipo (aquecer caminhando e
    // depois comecar os intervalos caminhando, por exemplo).
    final trocou =
        _lastCardioPhase != null &&
        (phase != _lastCardioPhase || warmup != _lastCardioWarmup);

    if (trocou) {
      _firedCardioAlerts.clear();
      FeedbackService.instance.alert(AlertLevel.urgent);
      if (_avisaPeloTimer) {
        // _lastCardioWarmup ainda guarda a fase anterior: so ela sabe se a
        // pessoa acabou de sair do aquecimento.
        _mostrarTrocaDeFaseAgora(
          cardio,
          saiuDoAquecimento: _lastCardioWarmup == true,
        );
      }
      _scheduleCardioNotification();
    } else if (_lastCardioPhase == null) {
      _scheduleCardioNotification();
    }
    _lastCardioPhase = phase;
    _lastCardioWarmup = warmup;

    // Avisos antes da troca: um aos 10 segundos e a contagem 3-2-1.
    final restante = cardio.remainingInPhase();
    if (restante > 0 && !_firedCardioAlerts.contains(restante)) {
      if (restante == 10) {
        _firedCardioAlerts.add(restante);
        FeedbackService.instance.alert(AlertLevel.warning);
        if (_avisaPeloTimer &&
            _ref.read(settingsProvider).notificationsEnabled) {
          final proxima = cardio.nextPhase();
          unawaited(
            NotificationService.instance.showCardioWarningNow(
              toRun: proxima == CardioPhase.running,
              lastPhase: proxima == CardioPhase.done,
              leavingWarmup: cardio.isWarmup(),
            ),
          );
        }
      } else if (restante <= 3) {
        _firedCardioAlerts.add(restante);
        FeedbackService.instance.alert(AlertLevel.urgent);
      }
    }
  }

  /// Avisa a troca que acabou de acontecer.
  ///
  /// [cardio] ja esta na fase nova, entao a fase que a pessoa deve adotar
  /// agora e a atual — nao a proxima, como no agendamento.
  void _mostrarTrocaDeFaseAgora(
    CardioSession cardio, {
    required bool saiuDoAquecimento,
  }) {
    if (!_ref.read(settingsProvider).notificationsEnabled) return;
    unawaited(
      NotificationService.instance.showCardioChangeNow(
        toRun: cardio.phase() == CardioPhase.running,
        lastPhase: false,
        leavingWarmup: saiuDoAquecimento,
      ),
    );
  }

  void _scheduleCardioNotification() {
    final cardio = state?.cardio;
    if (cardio == null || cardio.isPaused) return;
    if (!_ref.read(settingsProvider).notificationsEnabled) return;
    // Com o servico em primeiro plano de pe, quem avisa e o timer.
    if (_avisaPeloTimer) return;

    final restante = cardio.remainingInPhase();
    // Perguntar qual e a proxima fase em vez de deduzir da atual: com o
    // aquecimento, "estou caminhando" nao implica mais "o proximo e correr".
    final proxima = cardio.nextPhase();
    final ultima = proxima == CardioPhase.done;

    NotificationService.instance.scheduleCardioAlert(
      seconds: restante,
      toRun: proxima == CardioPhase.running,
      lastPhase: ultima,
      leavingWarmup: cardio.isWarmup(),
    );
  }

  // ------------------------------------------------------------------
  // Finalizacao
  // ------------------------------------------------------------------

  /// Salva o treino e aplica o progresso dos exercicios 100% concluidos.
  ///
  /// Regra preservada do React: so conta para o progresso o exercicio com
  /// **todas** as series marcadas.
  Future<FinishWorkoutResult> finish() async {
    // Se a corrida ainda estava rodando, encerra antes para registrar os
    // minutos percorridos — senao a sessao seria salva como se nada
    // tivesse sido feito.
    if (state?.cardio != null) stopCardio();

    final current = state;
    if (current == null) {
      throw const WorkoutError('Nenhum treino em andamento');
    }
    if (current.exercises.isEmpty) {
      throw const WorkoutError('Adicione pelo menos um exercício');
    }
    if (!current.hasAnyCompletedSet) {
      throw const WorkoutError(
        'Complete pelo menos uma série ou um trecho de corrida',
      );
    }

    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) {
      throw const WorkoutError('Usuário não autenticado');
    }

    state = current.copyWith(saving: true);

    try {
      final allUserExercises =
          _ref.read(userExercisesProvider).value ?? const <UserExercise>[];
      final byId = {for (final e in allUserExercises) e.id: e};

      final progressions = <ProgressionOutcome>[];
      final updates = <UserExercise>[];

      for (final workoutExercise in current.exercises) {
        if (!workoutExercise.isFullyCompleted) continue;
        final source = byId[workoutExercise.userExerciseId];
        if (source == null) continue;

        // Mantem o que foi efetivamente feito no treino antes de aplicar a
        // progressao: carga/reps na musculacao, tempos na corrida.
        final performed =
            workoutExercise.isCardio
                ? source.copyWith(
                  runSeconds: workoutExercise.runSeconds,
                  walkSeconds: workoutExercise.walkSeconds,
                  totalSeconds: workoutExercise.totalSeconds,
                  startsWithRun: workoutExercise.startsWithRun,
                  warmupSeconds: workoutExercise.warmupSeconds,
                  warmupIsRun: workoutExercise.warmupIsRun,
                )
                : source.copyWith(
                  currentWeight: workoutExercise.weight,
                  currentReps: workoutExercise.reps,
                  currentSets: workoutExercise.totalSets,
                );

        final outcome = performed.applyCompletedWorkout();
        updates.add(outcome.userExercise);
        if (outcome.reachedMilestone) progressions.add(outcome);
      }

      final session = WorkoutSession(
        id: '',
        userId: userId,
        startTime: current.startTime,
        endTime: DateTime.now(),
        duration: current.elapsedSeconds,
        category: current.categoryLabel,
        notes: current.notes,
        exercises: current.exercises,
      );

      final workoutId = await _ref
          .read(workoutRepositoryProvider)
          .saveWorkout(
            session: session,
            sources: byId,
            progressUpdates: updates,
          );

      _ticker?.cancel();
      _firedAlerts.clear();
      _lastCardioPhase = null;
      _lastCardioWarmup = null;
      await NotificationService.instance.cancelRestAlerts();
      await NotificationService.instance.cancelCardioAlerts();
      await WorkoutForegroundService.instance.stop();
      state = null;
      await _prefs.remove(_storageKey);

      return FinishWorkoutResult(
        workoutId: workoutId,
        progressions: progressions,
      );
    } catch (error) {
      state = state?.copyWith(saving: false);
      if (error is WorkoutError) rethrow;
      throw WorkoutError(_friendlyMessage(error));
    }
  }

  String _friendlyMessage(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('permission')) {
      return 'Sem permissão para salvar. Entre novamente e tente de novo.';
    }
    if (text.contains('unavailable') ||
        text.contains('network') ||
        text.contains('socket')) {
      return 'Sem conexão. Verifique sua internet e tente de novo.';
    }
    if (text.contains('deadline')) {
      return 'A operação demorou demais. Tente novamente.';
    }
    return 'Não foi possível salvar o treino. Tente novamente.';
  }
}

class WorkoutError implements Exception {
  const WorkoutError(this.message);
  final String message;

  @override
  String toString() => message;
}

final activeWorkoutProvider =
    StateNotifierProvider<ActiveWorkoutController, ActiveWorkout?>(
      (ref) => ActiveWorkoutController(ref),
    );
