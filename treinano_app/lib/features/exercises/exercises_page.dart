import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/exercise.dart';
import '../../data/models/user_exercise.dart';
import '../../providers/app_providers.dart';
import 'exercise_card.dart';
import 'exercise_form_sheet.dart';

class ExercisesPage extends ConsumerStatefulWidget {
  const ExercisesPage({super.key});

  @override
  ConsumerState<ExercisesPage> createState() => _ExercisesPageState();
}

class _ExercisesPageState extends ConsumerState<ExercisesPage> {
  final _search = TextEditingController();
  String _query = '';
  String _category = 'Todos';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final result = await showExerciseForm(context, title: 'Novo exercício');
    if (result == null || !mounted) return;

    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    try {
      await ref
          .read(exerciseRepositoryProvider)
          .createCustomExercise(
            userId: uid,
            name: result.name,
            category: result.category,
            description: result.description,
            imageUrl: result.imageUrl,
            videoUrl: result.videoUrl,
            initialWeight: result.weight,
            sets: result.sets,
            reps: result.reps,
            weightUnit: result.weightUnit,
            kind: result.kind,
            runSeconds: result.runSeconds,
            walkSeconds: result.walkSeconds,
            totalSeconds: result.totalSeconds,
            startsWithRun: result.startsWithRun,
            warmupSeconds: result.warmupSeconds,
            warmupIsRun: result.warmupIsRun,
          );
      if (mounted) {
        AppMessenger.success(context, 'Exercício criado com sucesso');
      }
    } catch (_) {
      if (mounted) {
        AppMessenger.error(context, 'Não foi possível criar o exercício.');
      }
    }
  }

  List<UserExercise> _filter(List<UserExercise> exercises) {
    final query = _query.trim().toLowerCase();
    return exercises.where((exercise) {
      final matchesQuery =
          query.isEmpty ||
          exercise.exercise.name.toLowerCase().contains(query) ||
          exercise.exercise.description.toLowerCase().contains(query);
      final matchesCategory =
          _category == 'Todos' || exercise.exercise.category == _category;
      return matchesQuery && matchesCategory;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final exercisesAsync = ref.watch(userExercisesProvider);
    final all = exercisesAsync.value ?? const <UserExercise>[];
    final filtered = _filter(all);

    final counts = <String, int>{};
    for (final exercise in all) {
      final category = exercise.exercise.category;
      counts[category] = (counts[category] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercícios'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar exercícios...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    suffixIcon:
                        _query.isEmpty
                            ? null
                            : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                  ),
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _CategoryChip(
                      label: 'Todos',
                      count: all.length,
                      selected: _category == 'Todos',
                      onTap: () => setState(() => _category = 'Todos'),
                    ),
                    for (final category in kExerciseCategories)
                      _CategoryChip(
                        label: category,
                        count: counts[category] ?? 0,
                        selected: _category == category,
                        onTap: () => setState(() => _category = category),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('Novo exercício'),
      ),
      body: exercisesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (error, _) => Padding(
              padding: const EdgeInsets.all(24),
              child: EmptyState(
                icon: Icons.cloud_off,
                message:
                    'Não foi possível carregar seus exercícios.\n'
                    'Verifique sua conexão e tente novamente.',
                actionLabel: 'Tentar de novo',
                onAction: () => ref.invalidate(userExercisesProvider),
              ),
            ),
        data: (_) {
          if (all.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: EmptyState(
                icon: Icons.fitness_center,
                message:
                    'Você ainda não cadastrou exercícios.\n'
                    'Crie o primeiro para começar a treinar.',
                actionLabel: 'Criar exercício',
                onAction: _create,
              ),
            );
          }

          if (filtered.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: EmptyState(
                icon: Icons.search_off,
                message: 'Nenhum exercício encontrado para esse filtro.',
                actionLabel: 'Limpar filtros',
                onAction: () {
                  _search.clear();
                  setState(() {
                    _query = '';
                    _category = 'Todos';
                  });
                },
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final exercise = filtered[index];
              return ExerciseCard(
                userExercise: exercise,
                onTap: () => context.push('/exercises/${exercise.id}'),
              );
            },
          );
        },
      ),
      backgroundColor: colors.background,
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? colors.accent : colors.surface,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : colors.textMuted,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    color:
                        selected
                            ? Colors.white.withValues(alpha: 0.8)
                            : colors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
