import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/user_profile.dart';

/// Formulario das informacoes pessoais — os mesmos campos e opcoes do
/// bloco "Informações Pessoais" do Profile.jsx.
Future<UserProfile?> showPersonalInfoSheet(
  BuildContext context, {
  required UserProfile profile,
}) {
  return showModalBottomSheet<UserProfile>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _PersonalInfoSheet(profile: profile),
  );
}

class _PersonalInfoSheet extends StatefulWidget {
  const _PersonalInfoSheet({required this.profile});

  final UserProfile profile;

  @override
  State<_PersonalInfoSheet> createState() => _PersonalInfoSheetState();
}

class _PersonalInfoSheetState extends State<_PersonalInfoSheet> {
  late final _height = TextEditingController(
    text: widget.profile.height?.toStringAsFixed(0) ?? '',
  );
  late final _weight = TextEditingController(
    text: widget.profile.weight?.toString() ?? '',
  );
  late final _targetWeight = TextEditingController(
    text: widget.profile.targetWeight?.toString() ?? '',
  );
  late final _age = TextEditingController(
    text: widget.profile.age?.toString() ?? '',
  );
  late final _bio = TextEditingController(text: widget.profile.bio ?? '');

  late String? _goal = widget.profile.goal;
  late String? _experience = widget.profile.experienceLevel;
  late String? _trainingTime = widget.profile.trainingTime;
  late int _weeklyGoal = widget.profile.weeklyGoal.clamp(2, 7);

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    _targetWeight.dispose();
    _age.dispose();
    _bio.dispose();
    super.dispose();
  }

  double? _parseDouble(TextEditingController controller) {
    final text = controller.text.replaceAll(',', '.').trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  void _save() {
    Navigator.of(context).pop(
      widget.profile.copyWith(
        clearNumbers: true,
        height: _parseDouble(_height),
        weight: _parseDouble(_weight),
        targetWeight: _parseDouble(_targetWeight),
        age: int.tryParse(_age.text.trim()),
        goal: _goal,
        experienceLevel: _experience,
        trainingTime: _trainingTime,
        weeklyGoal: _weeklyGoal,
        bio: _bio.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.96,
      minChildSize: 0.5,
      builder:
          (context, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Informações pessoais',
                        style: TextStyle(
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
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottomInset),
                  children: [
                    const _GroupLabel('Informações físicas'),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _height,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Altura (cm)',
                              hintText: '175',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _age,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Idade',
                              hintText: '25',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _weight,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Peso atual (kg)',
                              hintText: '70',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _targetWeight,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Meta de peso (kg)',
                              hintText: '75',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const _GroupLabel('Objetivos e experiência'),
                    DropdownButtonFormField<String>(
                      initialValue: _goal,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Objetivo principal',
                      ),
                      items: [
                        for (final entry in ProfileOptions.goals.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (value) => setState(() => _goal = value),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _experience,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Nível de experiência',
                      ),
                      items: [
                        for (final entry
                            in ProfileOptions.experienceLevels.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (value) => setState(() => _experience = value),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _trainingTime,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Há quanto tempo treina',
                      ),
                      items: [
                        for (final entry
                            in ProfileOptions.trainingTimes.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged:
                          (value) => setState(() => _trainingTime = value),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<int>(
                      initialValue: _weeklyGoal,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Meta de treinos por semana',
                      ),
                      items: [
                        for (var i = 2; i <= 7; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              i == 7
                                  ? 'Todos os dias'
                                  : '$i treinos por semana',
                            ),
                          ),
                      ],
                      onChanged:
                          (value) => setState(() => _weeklyGoal = value ?? 3),
                    ),
                    const SizedBox(height: 22),
                    const _GroupLabel('Sobre você'),
                    TextField(
                      controller: _bio,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Bio',
                        hintText: 'Uma frase que te motiva',
                        alignLabelWithHint: true,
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
                ),
              ),
            ],
          ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    );
  }
}
