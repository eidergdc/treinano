import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/exercise.dart';

/// Template de treino — os mesmos cinco do `WorkoutTemplates.jsx`.
class WorkoutTemplate {
  const WorkoutTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.categories,
    required this.color,
    required this.estimatedMinutes,
  });

  final String id;
  final String name;
  final String description;
  final List<String> categories;
  final Color color;
  final int estimatedMinutes;
}

const List<WorkoutTemplate> kWorkoutTemplates = [
  WorkoutTemplate(
    id: 'push',
    name: 'Push (Empurrar)',
    description: 'Peito, Ombros e Tríceps',
    categories: ['Peito', 'Ombros', 'Tríceps'],
    color: Color(0xFFFF4500),
    estimatedMinutes: 45,
  ),
  WorkoutTemplate(
    id: 'pull',
    name: 'Pull (Puxar)',
    description: 'Costas e Bíceps',
    categories: ['Costas', 'Bíceps'],
    color: Color(0xFF4A90E2),
    estimatedMinutes: 40,
  ),
  WorkoutTemplate(
    id: 'legs',
    name: 'Legs (Pernas)',
    description: 'Pernas completo',
    categories: ['Pernas', 'Glúteos', 'Panturrilha'],
    color: Color(0xFF28A745),
    estimatedMinutes: 50,
  ),
  WorkoutTemplate(
    id: 'upper',
    name: 'Upper Body',
    description: 'Parte superior completa',
    categories: ['Peito', 'Costas', 'Ombros', 'Bíceps', 'Tríceps'],
    color: Color(0xFF6F42C1),
    estimatedMinutes: 60,
  ),
  WorkoutTemplate(
    id: 'fullbody',
    name: 'Full Body',
    description: 'Corpo inteiro',
    categories: ['Peito', 'Costas', 'Pernas', 'Ombros'],
    color: Color(0xFFFD7E14),
    estimatedMinutes: 70,
  ),
];

/// Folha de selecao de grupos musculares, com atalho para os templates.
/// Devolve a lista escolhida, ou `null` se o usuario cancelar.
Future<List<String>?> showGroupPicker(
  BuildContext context, {
  List<String> initial = const [],
  Map<String, int> exerciseCountByCategory = const {},
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder:
        (context) => _GroupPickerSheet(
          initial: initial,
          exerciseCountByCategory: exerciseCountByCategory,
        ),
  );
}

class _GroupPickerSheet extends StatefulWidget {
  const _GroupPickerSheet({
    required this.initial,
    required this.exerciseCountByCategory,
  });

  final List<String> initial;
  final Map<String, int> exerciseCountByCategory;

  @override
  State<_GroupPickerSheet> createState() => _GroupPickerSheetState();
}

class _GroupPickerSheetState extends State<_GroupPickerSheet> {
  late final Set<String> _selected = {...widget.initial};
  bool _showTemplates = false;

  int _countFor(List<String> categories) {
    return categories.fold(
      0,
      (acc, c) => acc + (widget.exerciseCountByCategory[c] ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _showTemplates
                          ? 'Templates de treino'
                          : 'Selecione os grupos musculares',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _showTemplates
                          ? 'Escolha uma combinação pronta'
                          : 'Você pode escolher mais de um grupo',
                      style: TextStyle(color: colors.textMuted, fontSize: 13),
                    ),
                  ),
                  TextButton.icon(
                    onPressed:
                        () => setState(() => _showTemplates = !_showTemplates),
                    icon: Icon(
                      _showTemplates ? Icons.grid_view : Icons.bookmark_outline,
                      size: 18,
                    ),
                    label: Text(_showTemplates ? 'Grupos' : 'Templates'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child:
                  _showTemplates
                      ? _buildTemplates(scrollController)
                      : _buildCategories(scrollController),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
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
                      child: FilledButton.icon(
                        onPressed:
                            _selected.isEmpty
                                ? null
                                : () => Navigator.of(
                                  context,
                                ).pop(_selected.toList()),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(
                          _selected.isEmpty
                              ? 'Iniciar treino'
                              : 'Iniciar (${_selected.length})',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCategories(ScrollController controller) {
    final colors = context.colors;

    return GridView.builder(
      controller: controller,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.4,
      ),
      itemCount: kExerciseCategories.length,
      itemBuilder: (context, index) {
        final category = kExerciseCategories[index];
        final selected = _selected.contains(category);
        final count = widget.exerciseCountByCategory[category] ?? 0;

        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap:
              () => setState(() {
                selected ? _selected.remove(category) : _selected.add(category);
              }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.accent : colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  category,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : colors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  count == 0
                      ? 'sem exercícios'
                      : '$count ${count == 1 ? 'exercício' : 'exercícios'}',
                  style: TextStyle(
                    fontSize: 11,
                    color:
                        selected
                            ? Colors.white.withValues(alpha: 0.85)
                            : colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTemplates(ScrollController controller) {
    final colors = context.colors;

    return ListView.separated(
      controller: controller,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: kWorkoutTemplates.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final template = kWorkoutTemplates[index];
        final count = _countFor(template.categories);

        return AppCard(
          onTap:
              () => setState(() {
                _selected
                  ..clear()
                  ..addAll(template.categories);
                _showTemplates = false;
              }),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: template.color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.fitness_center, color: template.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      template.description,
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '~${template.estimatedMinutes} min · '
                      '$count ${count == 1 ? 'exercício' : 'exercícios'} seus',
                      style: TextStyle(
                        fontSize: 11,
                        color: count == 0 ? colors.textMuted : template.color,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textMuted),
            ],
          ),
        );
      },
    );
  }
}
