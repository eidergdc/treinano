import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/user_exercise.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../../services/feedback_service.dart';
import '../exercises/video_player_page.dart';
import 'active_workout_controller.dart';
import 'cardio_editor.dart';
import 'cardio_exercise_tile.dart';
import 'cardio_progression_sheet.dart';
import 'group_picker_sheet.dart';
import 'progression_sheet.dart';
import 'rest_timer_bar.dart';
import 'workout_exercise_tile.dart';

class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(activeWorkoutProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(workout == null ? 'Treinar' : 'Treino em andamento'),
        actions: [
          if (workout != null)
            IconButton(
              tooltip: 'Cancelar treino',
              icon: const Icon(Icons.close),
              onPressed: () => _confirmCancel(context, ref),
            ),
        ],
      ),
      body:
          workout == null
              ? const _NoWorkoutView()
              : _ActiveWorkoutView(workout: workout),
    );
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Cancelar treino',
      message: 'Todo o progresso deste treino será descartado. Tem certeza?',
      confirmLabel: 'Cancelar treino',
      cancelLabel: 'Voltar',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    ref.read(activeWorkoutProvider.notifier).cancel();
    AppMessenger.info(context, 'Treino cancelado');
    context.go('/dashboard');
  }
}

/// Tela antes de iniciar o treino.
class _NoWorkoutView extends ConsumerWidget {
  const _NoWorkoutView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final exercises = ref.watch(userExercisesProvider).value ?? const [];

    final counts = <String, int>{};
    for (final exercise in exercises) {
      final category = exercise.exercise.category;
      counts[category] = (counts[category] ?? 0) + 1;
    }

    Future<void> start() async {
      final groups = await showGroupPicker(
        context,
        exerciseCountByCategory: counts,
      );
      if (groups == null || groups.isEmpty || !context.mounted) return;
      ref.read(activeWorkoutProvider.notifier).start(groups);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 20),
        Icon(Icons.fitness_center, size: 72, color: colors.accent),
        const SizedBox(height: 18),
        const Text(
          'Pronto para começar?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Escolha os grupos musculares de hoje e o app monta a lista com '
          'os seus exercícios daquela categoria.',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.textMuted, height: 1.4),
        ),
        const SizedBox(height: 28),
        if (exercises.isEmpty)
          EmptyState(
            icon: Icons.add_circle_outline,
            message: 'Você ainda não tem exercícios cadastrados.',
            actionLabel: 'Cadastrar exercício',
            onAction: () => context.go('/exercises'),
          )
        else
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
            ),
            onPressed: start,
            icon: const Icon(Icons.play_arrow),
            label: const Text(
              'Escolher grupos e iniciar',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }
}

/// Tela durante o treino.
class _ActiveWorkoutView extends ConsumerWidget {
  const _ActiveWorkoutView({required this.workout});

  final ActiveWorkout workout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(activeWorkoutProvider.notifier);
    final allExercises = ref.watch(userExercisesProvider).value ?? const [];

    final inWorkout = workout.exercises.map((e) => e.userExerciseId).toSet();
    final available =
        allExercises
            .where(
              (e) =>
                  workout.groups.contains(e.exercise.category) &&
                  !inWorkout.contains(e.id),
            )
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            children: [
              WorkoutClock(
                elapsedSeconds: workout.elapsedSeconds,
                completedSets: workout.completedSets,
                totalSets: workout.totalSets,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final group in workout.groups)
                          AppChip(label: group),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          // O cronometro de descanso FLUTUA sobre a lista em vez de ser
          // inserido acima dela.
          //
          // Antes ele entrava na coluna do cabecalho, empurrando a lista
          // uns 160px para baixo toda vez que um descanso comecava — e o
          // exercicio atual saia da tela justamente no momento em que voce
          // precisa dele.
          child: Stack(
            children: [
              Positioned.fill(
                child:
                    workout.exercises.isEmpty
                        ? _AddExercisesView(available: available)
                        : _ExerciseListView(
                          workout: workout,
                          available: available,
                        ),
              ),
              if (workout.rest != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: RestTimerPanel(
                    rest: workout.rest!,
                    onAdd: () => controller.adjustRest(30),
                    onSkip: controller.stopRest,
                  ),
                ),
            ],
          ),
        ),
        if (workout.exercises.isNotEmpty) _WorkoutFooter(workout: workout),
      ],
    );
  }
}

class _AddExercisesView extends ConsumerWidget {
  const _AddExercisesView({required this.available});

  final List<UserExercise> available;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(activeWorkoutProvider.notifier);
    final workout = ref.watch(activeWorkoutProvider);

    if (available.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: EmptyState(
          icon: Icons.search_off,
          message:
              'Você não tem exercícios cadastrados em '
              '${workout?.groups.join(', ') ?? 'nenhum grupo'}.\n'
              'Cadastre um para montar o treino.',
          actionLabel: 'Ir para Exercícios',
          onAction: () => context.go('/exercises'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Exercícios disponíveis',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                controller.addExercises(available);
                FeedbackService.instance.success();
              },
              icon: const Icon(Icons.playlist_add, size: 18),
              label: Text('Todos (${available.length})'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...available.map(
          (exercise) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AvailableExerciseTile(
              userExercise: exercise,
              onAdd: () {
                controller.addExercise(exercise);
                FeedbackService.instance.tap();
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ExerciseListView extends ConsumerStatefulWidget {
  const _ExerciseListView({required this.workout, required this.available});

  final ActiveWorkout workout;
  final List<UserExercise> available;

  @override
  ConsumerState<_ExerciseListView> createState() => _ExerciseListViewState();
}

class _ExerciseListViewState extends ConsumerState<_ExerciseListView> {
  /// Uma chave por exercicio, para conseguir rolar ate ele.
  final Map<String, GlobalKey> _keys = {};

  ActiveWorkout get workout => widget.workout;
  List<UserExercise> get available => widget.available;

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  @override
  void didUpdateWidget(covariant _ExerciseListView old) {
    super.didUpdateWidget(old);
    // Sempre que o exercicio atual muda, traz ele de volta para a tela.
    if (old.workout.currentExerciseIndex != workout.currentExerciseIndex) {
      _revelarAtual();
    }
  }

  void _revelarAtual() {
    final index = workout.currentExerciseIndex;
    if (index < 0 || index >= workout.exercises.length) return;
    final key = _keys[workout.exercises[index].id];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = key?.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        // Deixa o cartao proximo ao topo, com uma folga.
        alignment: 0.08,
      );
    });
  }

  Future<void> _editCardio(BuildContext context, int index) async {
    final exercise = workout.exercises[index];
    final result = await showCardioEditor(
      context,
      name: exercise.exercise.name,
      runSeconds: exercise.runSeconds,
      walkSeconds: exercise.walkSeconds,
      totalSeconds: exercise.totalSeconds,
      startsWithRun: exercise.startsWithRun,
      warmupSeconds: exercise.warmupSeconds,
      warmupIsRun: exercise.warmupIsRun,
    );
    if (result == null) return;

    ref
        .read(activeWorkoutProvider.notifier)
        .editCardio(
          index,
          runSeconds: result.runSeconds,
          walkSeconds: result.walkSeconds,
          totalSeconds: result.totalSeconds,
          startsWithRun: result.startsWithRun,
          warmupSeconds: result.warmupSeconds,
          warmupIsRun: result.warmupIsRun,
        );
  }

  Future<void> _editExercise(
    BuildContext context,
    WidgetRef ref,
    int index,
  ) async {
    final exercise = workout.exercises[index];
    final result = await showSetEditor(
      context,
      name: exercise.exercise.name,
      weight: exercise.weight,
      reps: exercise.reps,
      sets: exercise.totalSets,
      unit: exercise.weightUnit,
    );
    if (result == null) return;

    ref
        .read(activeWorkoutProvider.notifier)
        .editExercise(
          index,
          weight: result.weight,
          reps: result.reps,
          sets: result.sets,
        );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(activeWorkoutProvider.notifier);

    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        // A legenda fala de repeticoes e carga: num treino so de corrida
        // ela nao descreve nada do que esta na tela.
        if (workout.exercises.any((e) => !e.isCardio))
          const SliverToBoxAdapter(child: _ProgressionLegend()),
        SliverReorderableList(
          itemCount: workout.exercises.length,
          onReorderItem: controller.reorderExercises,
          itemBuilder: (context, index) {
            final exercise = workout.exercises[index];
            return Padding(
              key: ValueKey(exercise.id),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: KeyedSubtree(
                key: _keyFor(exercise.id),
                child:
                    exercise.isCardio
                        ? CardioExerciseTile(
                          index: index,
                          workoutExercise: exercise,
                          isCurrent: workout.currentExerciseIndex == index,
                          session:
                              workout.cardio?.workoutExerciseId == exercise.id
                                  ? workout.cardio
                                  : null,
                          onStart: () => controller.startCardio(index),
                          onPause: controller.pauseCardio,
                          onResume: controller.resumeCardio,
                          onStop: controller.stopCardio,
                          onEdit: () => _editCardio(context, index),
                          onRemove: () => controller.removeExercise(index),
                        )
                        : WorkoutExerciseTile(
                          index: index,
                          workoutExercise: exercise,
                          isCurrent: workout.currentExerciseIndex == index,
                          onToggleSet:
                              (setIndex) =>
                                  controller.toggleSet(index, setIndex),
                          onSetCurrent:
                              () => controller.setCurrentExercise(index),
                          onEdit: () => _editExercise(context, ref, index),
                          onRemove: () => controller.removeExercise(index),
                          onShowMedia: () => _showMedia(context, exercise),
                        ),
              ),
            );
          },
        ),
        if (available.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Adicionar mais',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => controller.addExercises(available),
                        child: Text('Todos (${available.length})'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...available.map(
                    (exercise) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AvailableExerciseTile(
                        userExercise: exercise,
                        onAdd: () {
                          controller.addExercise(exercise);
                          FeedbackService.instance.tap();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Espaco extra quando o cronometro de descanso esta flutuando
        // sobre a lista, para ele nao cobrir o ultimo exercicio.
        SliverToBoxAdapter(
          child: SizedBox(height: workout.rest != null ? 230 : 20),
        ),
      ],
    );
  }

  void _showMedia(BuildContext context, WorkoutExercise exercise) {
    if (exercise.exercise.hasVideo) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => VideoPlayerPage(
                title: exercise.exercise.name,
                url: exercise.exercise.videoUrl,
              ),
        ),
      );
      return;
    }
    if (exercise.exercise.hasImage) {
      showDialog<void>(
        context: context,
        builder:
            (context) => Dialog(
              backgroundColor: Colors.transparent,
              child: InteractiveViewer(
                child: Image.network(exercise.exercise.imageUrl),
              ),
            ),
      );
    }
  }
}

class _ProgressionLegend extends StatelessWidget {
  const _ProgressionLegend();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Progressão:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.textMuted,
              ),
            ),
            _LegendDot(color: AppColors.repsBeginner, label: '8 reps'),
            _LegendDot(color: AppColors.repsIntermediate, label: '10 reps'),
            _LegendDot(color: AppColors.repsAdvanced, label: '12 reps'),
            Text(
              '→ depois, mais carga',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11, color: colors.textMuted)),
      ],
    );
  }
}

class _AvailableExerciseTile extends StatelessWidget {
  const _AvailableExerciseTile({
    required this.userExercise,
    required this.onAdd,
  });

  final UserExercise userExercise;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onAdd,
      child: Row(
        children: [
          ExerciseThumbnail(imageUrl: userExercise.exercise.imageUrl, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userExercise.exercise.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${userExercise.exercise.category} · '
                  '${userExercise.weightLabel} · '
                  '${userExercise.schemeLabel}',
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
              ],
            ),
          ),
          Icon(Icons.add_circle, color: colors.accent),
        ],
      ),
    );
  }
}

class _WorkoutFooter extends ConsumerStatefulWidget {
  const _WorkoutFooter({required this.workout});

  final ActiveWorkout workout;

  @override
  ConsumerState<_WorkoutFooter> createState() => _WorkoutFooterState();
}

class _WorkoutFooterState extends ConsumerState<_WorkoutFooter> {
  bool _finishing = false;

  Future<void> _finish() async {
    final workout = widget.workout;

    if (!workout.hasAnyCompletedSet) {
      AppMessenger.error(
        context,
        'Marque pelo menos uma série antes de finalizar.',
      );
      return;
    }

    final confirmed = await _showSummary();
    if (!confirmed || !mounted) return;

    // Tudo o que vem depois do `finish()` precisa sobreviver a este widget.
    //
    // `finish()` zera o treino ativo, e o rodape so existe enquanto houver
    // exercicios — ou seja, ele e DESMONTADO no meio desta funcao. Com
    // `context`/`ref`/`mounted` daqui, o modal de progressao simplesmente
    // nao abria (e a navegacao para o dashboard tambem nao acontecia),
    // dependendo de qual frame rodasse primeiro.
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final sheetContext = Navigator.of(context, rootNavigator: true).context;
    final controller = ref.read(activeWorkoutProvider.notifier);
    final exercises = ref.read(exerciseRepositoryProvider);

    setState(() => _finishing = true);
    try {
      final result = await controller.finish();

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.success,
            content: Text(
              'Treino finalizado com sucesso!',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      FeedbackService.instance.success();

      // Um modal por exercicio que fechou os 10 treinos. O React so
      // mostrava o primeiro e descartava os demais.
      for (final outcome in result.progressions) {
        // `sheetContext` e o contexto do proprio Navigator raiz, nao o
        // deste widget: ele continua valido depois do rodape sumir, que e
        // justamente o motivo de te-lo capturado.
        if (outcome.userExercise.isCardio) {
          final escolha = await showCardioProgressionSheet(
            // ignore: use_build_context_synchronously
            sheetContext,
            outcome: outcome,
          );
          if (escolha == null) continue;
          await exercises.applyCardioProgression(
            outcome.userExercise.id,
            runSeconds: escolha.runSeconds,
            walkSeconds: escolha.walkSeconds,
            level: escolha.level,
            startsWithRun: escolha.startsWithRun,
            warmupSeconds: escolha.warmupSeconds,
            warmupIsRun: escolha.warmupIsRun,
          );
          continue;
        }

        final choice = await showProgressionSheet(
          // ignore: use_build_context_synchronously
          sheetContext,
          outcome: outcome,
        );
        if (choice == null) continue;
        await exercises.applyProgression(
          outcome.userExercise.id,
          weight: choice.weight,
          reps: choice.reps,
          level: choice.level,
        );
      }

      router.go('/dashboard');
    } on WorkoutError catch (error) {
      if (mounted) AppMessenger.error(context, error.message);
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  /// Resumo antes de salvar, com quais exercicios vao contar para o
  /// progresso (so os 100% completos).
  Future<bool> _showSummary() async {
    final colors = context.colors;
    final workout = widget.workout;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (context) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.65,
            maxChildSize: 0.9,
            minChildSize: 0.4,
            builder:
                (context, scrollController) => Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Finalizar treino',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(context).pop(false),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                _SummaryStat(
                                  label: 'Tempo',
                                  value: Fmt.timer(workout.elapsedSeconds),
                                ),
                                _SummaryStat(
                                  label: 'Exercícios',
                                  value: '${workout.exercises.length}',
                                ),
                                _SummaryStat(
                                  label: 'Séries',
                                  value:
                                      '${workout.completedSets}/${workout.totalSets}',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (final exercise in workout.exercises)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Icon(
                                    exercise.isFullyCompleted
                                        ? Icons.check_circle
                                        : exercise.isStarted
                                        ? Icons.error_outline
                                        : Icons.radio_button_unchecked,
                                    size: 18,
                                    color:
                                        exercise.isFullyCompleted
                                            ? AppColors.success
                                            : exercise.isStarted
                                            ? AppColors.warning
                                            : colors.textMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      exercise.exercise.name,
                                      style: const TextStyle(fontSize: 13.5),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${exercise.completedSets}/${exercise.totalSets}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '💡 Só os exercícios com todas as séries marcadas '
                              'contam para o progresso rumo aos 10 treinos.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed:
                                    () => Navigator.of(context).pop(false),
                                child: const Text('Voltar'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton(
                                onPressed:
                                    () => Navigator.of(context).pop(true),
                                child: const Text('Finalizar e salvar'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
          ),
    );

    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final workout = widget.workout;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed:
                    _finishing ? null : () => _startRest(context, workout),
                icon: const Icon(Icons.hourglass_empty, size: 18),
                // O padding padrao do botao nao cabe neste terco da linha:
                // sobrava menos espaco que a palavra, e "Descanso" quebrava
                // no meio. Apertando as laterais o rotulo cabe inteiro.
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                label: const Text(
                  'Descanso',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: _finishing ? null : _finish,
                icon:
                    _finishing
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Icon(Icons.check),
                label: Text(_finishing ? 'Salvando...' : 'Finalizar treino'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startRest(BuildContext context, ActiveWorkout workout) {
    ref.read(activeWorkoutProvider.notifier).startRest(isExerciseRest: false);
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: colors.textMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
        ],
      ),
    );
  }
}

/// Edicao rapida de carga / reps / numero de series durante o treino.
class SetEditorResult {
  const SetEditorResult({
    required this.weight,
    required this.reps,
    required this.sets,
  });

  final double weight;
  final int reps;
  final int sets;
}

Future<SetEditorResult?> showSetEditor(
  BuildContext context, {
  required String name,
  required double weight,
  required int reps,
  required int sets,
  required String unit,
}) {
  return showModalBottomSheet<SetEditorResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder:
        (context) => _SetEditorSheet(
          name: name,
          weight: weight,
          reps: reps,
          sets: sets,
          unit: unit,
        ),
  );
}

class _SetEditorSheet extends StatefulWidget {
  const _SetEditorSheet({
    required this.name,
    required this.weight,
    required this.reps,
    required this.sets,
    required this.unit,
  });

  final String name;
  final double weight;
  final int reps;
  final int sets;
  final String unit;

  @override
  State<_SetEditorSheet> createState() => _SetEditorSheetState();
}

class _SetEditorSheetState extends State<_SetEditorSheet> {
  late final _weight = TextEditingController(text: Fmt.weight(widget.weight));
  late final _reps = TextEditingController(text: '${widget.reps}');
  late final _sets = TextEditingController(text: '${widget.sets}');

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _sets.dispose();
    super.dispose();
  }

  void _save() {
    final weight = double.tryParse(_weight.text.replaceAll(',', '.'));
    final reps = int.tryParse(_reps.text);
    final sets = int.tryParse(_sets.text);

    if (weight == null ||
        weight < 0 ||
        reps == null ||
        reps < 1 ||
        sets == null ||
        sets < 1) {
      AppMessenger.error(context, 'Preencha valores válidos');
      return;
    }

    Navigator.of(
      context,
    ).pop(SetEditorResult(weight: weight, reps: reps, sets: sets));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(labelText: 'Peso (${widget.unit})'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _reps,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Repetições'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _sets,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Séries'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Alterar aqui vale para este treino e, ao finalizar, passa a '
              'ser a carga oficial do exercício.',
              style: TextStyle(fontSize: 12, color: context.colors.textMuted),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Salvar'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
