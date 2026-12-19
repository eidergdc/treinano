import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/user_exercise.dart';

/// O que o usuario escolheu no modal de progressao.
class ProgressionChoice {
  const ProgressionChoice({
    required this.weight,
    required this.reps,
    required this.level,
  });

  final double weight;
  final int reps;
  final int level;
}

/// Modal exibido quando um exercicio fecha os 10 treinos.
///
/// Porta o `ProgressionSuggestionModal.jsx`. Ao fechar sem escolher, vale a
/// evolucao automatica que o app ja aplicou (8 → 10 → 12 reps, depois mais
/// carga) — e exatamente o que o React fazia, mas sem deixar claro; aqui o
/// botao diz o que vai acontecer.
Future<ProgressionChoice?> showProgressionSheet(
  BuildContext context, {
  required ProgressionOutcome outcome,
}) {
  return showModalBottomSheet<ProgressionChoice>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    useSafeArea: true,
    builder: (context) => _ProgressionSheet(outcome: outcome),
  );
}

class _ProgressionSheet extends StatefulWidget {
  const _ProgressionSheet({required this.outcome});

  final ProgressionOutcome outcome;

  @override
  State<_ProgressionSheet> createState() => _ProgressionSheetState();
}

class _ProgressionSheetState extends State<_ProgressionSheet> {
  late final ConfettiController _confetti = ConfettiController(
    duration: const Duration(seconds: 2),
  )..play();

  /// Comeca em "manter o que o app ja aplicou".
  ///
  /// Antes comecava em `'reps'`, e aquela opcao gravava
  /// `weight: _previous.currentWeight` — a carga de ANTES da evolucao. Num
  /// exercicio que acabara de fechar o ciclo no nivel 2 (quando a regra
  /// manda subir a carga), tocar em "Aplicar progressao" sem mexer no radio
  /// **desfazia o aumento de peso** que tinha acabado de ser salvo. Era
  /// exatamente o "escolho aumentar e ele nao registra".
  String _option = 'auto';
  final _customWeight = TextEditingController();
  final _customReps = TextEditingController();

  UserExercise get _previous => widget.outcome.previous;
  UserExercise get _applied => widget.outcome.userExercise;

  /// A evolucao automatica mexeu na carga? (acontece ao fechar o nivel 2)
  bool get _weightWentUp => _applied.currentWeight > _previous.currentWeight;

  @override
  void dispose() {
    _confetti.dispose();
    _customWeight.dispose();
    _customReps.dispose();
    super.dispose();
  }

  /// As opcoes de progressao.
  ///
  /// Regra que ficou valendo: **nenhuma opcao reduz a carga**. A evolucao
  /// automatica ja foi gravada quando o treino terminou; o que este modal
  /// faz e permitir trocar por outra coisa — nunca voltar atras sem a
  /// pessoa pedir isso de forma explicita (opcao "Personalizado").
  Map<String, _Option> get _options {
    final unit = _previous.weightUnit;
    final increment = _previous.weightIncrement;
    final heavier = _previous.currentWeight + increment;

    return {
      'auto': _Option(
        title: 'Manter a evolução aplicada',
        description:
            _weightWentUp
                ? 'Você fechou o ciclo: carga nova e volta para 8 repetições'
                : 'Mesma carga, subindo para ${_applied.currentReps} repetições',
        icon: Icons.auto_awesome,
        color: AppColors.success,
        weight: _applied.currentWeight,
        reps: _applied.currentReps,
        level: _applied.progressLevel,
        preview: '${_applied.weightLabel} · ${_applied.schemeLabel}',
      ),
      // So faz sentido oferecer "subir a carga" quando a evolucao
      // automatica NAO subiu — senao seriam duas opcoes identicas.
      if (!_weightWentUp)
        'weight': _Option(
          title: 'Aumentar o peso agora',
          description:
              'Pular as repetições e já ir para ${_previous.currentSets}x8 '
              'com mais carga',
          icon: Icons.fitness_center,
          color: AppColors.primary,
          weight: heavier,
          reps: 8,
          level: 0,
          preview:
              '${Fmt.weightWithUnit(heavier, unit)} · '
              '${_previous.currentSets}x8',
        ),
      'custom': _Option(
        title: 'Personalizado',
        description: 'Definir carga e repetições manualmente',
        icon: Icons.edit,
        color: AppColors.secondary,
        weight: _applied.currentWeight,
        reps: _applied.currentReps,
        level: _applied.progressLevel,
        preview: '',
      ),
    };
  }

  void _apply() {
    final option = _options[_option]!;

    if (_option == 'custom') {
      final weight = double.tryParse(_customWeight.text.replaceAll(',', '.'));
      final reps = int.tryParse(_customReps.text);
      if (weight == null || reps == null || weight < 0 || reps <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informe peso e repetições válidos')),
        );
        return;
      }
      Navigator.of(
        context,
      ).pop(ProgressionChoice(weight: weight, reps: reps, level: 0));
      return;
    }

    Navigator.of(context).pop(
      ProgressionChoice(
        weight: option.weight,
        reps: option.reps,
        level: option.level,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final options = _options;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        // A folha inteira sobe junto com o teclado.
        //
        // Antes isto era um `DraggableScrollableSheet`, que se dimensiona
        // por fracao da tela e ignora o teclado: ao escolher
        // "Personalizado", o teclado numerico cobria os botoes de acao e
        // nao havia como concluir a progressao.
        Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  MediaQuery.of(context).size.height * 0.92 - bottomInset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.trending_up,
                              color: colors.accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Parabéns! 🎉',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Você completou $kWorkoutsPerLevel treinos de '
                                  '${_previous.exercise.name}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Como estava',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_previous.schemeLabel} · '
                                    '${_previous.weightLabel}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.arrow_forward, color: colors.textMuted),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Já aplicado',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_applied.schemeLabel} · '
                                    '${_applied.weightLabel}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: colors.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Quer ajustar para outra coisa?',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final entry in options.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _OptionTile(
                            option: entry.value,
                            selected: _option == entry.key,
                            onTap: () => setState(() => _option = entry.key),
                          ),
                        ),
                      if (_option == 'custom') ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customWeight,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  labelText:
                                      'Novo peso (${_previous.weightUnit})',
                                  hintText: Fmt.weight(_applied.currentWeight),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _customReps,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Repetições',
                                  hintText: '${_applied.currentReps}',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '💡 A progressão gradual é o que faz o músculo '
                          'continuar respondendo. Suba carga ou repetições aos '
                          'poucos, sem pressa.',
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
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Fechar'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: _apply,
                            child: const Text('Aplicar progressão'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirectionality: BlastDirectionality.explosive,
          numberOfParticles: 24,
          gravity: 0.25,
          shouldLoop: false,
          colors: const [
            AppColors.primary,
            AppColors.secondary,
            AppColors.success,
            AppColors.warning,
          ],
        ),
      ],
    );
  }
}

class _Option {
  const _Option({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.weight,
    required this.reps,
    required this.level,
    required this.preview,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final double weight;
  final int reps;
  final int level;
  final String preview;
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _Option option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:
              selected ? option.color.withValues(alpha: 0.10) : colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? option.color : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: option.color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(option.icon, size: 19, color: option.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    option.description,
                    style: TextStyle(fontSize: 12, color: colors.textMuted),
                  ),
                  if (option.preview.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Novo: ${option.preview}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: option.color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? option.color : Colors.transparent,
                border: Border.all(
                  color: selected ? option.color : colors.border,
                  width: 2,
                ),
              ),
              child:
                  selected
                      ? const Icon(Icons.check, size: 12, color: Colors.white)
                      : null,
            ),
          ],
        ),
      ),
    );
  }
}
