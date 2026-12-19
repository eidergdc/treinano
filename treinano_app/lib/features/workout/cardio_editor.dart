import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/user_exercise.dart';

/// Tempos escolhidos para a corrida.
class CardioPlanResult {
  const CardioPlanResult({
    required this.runSeconds,
    required this.walkSeconds,
    required this.totalSeconds,
    this.startsWithRun = true,
    this.warmupSeconds = 0,
    this.warmupIsRun = false,
  });

  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;

  /// Se o ciclo de intervalos abre correndo ou caminhando.
  final bool startsWithRun;

  /// Aquecimento antes dos intervalos, dentro da duração total.
  final int warmupSeconds;

  /// Se o aquecimento é correndo (o padrão é caminhando).
  final bool warmupIsRun;
}

/// Ajusta corrida, caminhada e duração total.
///
/// Usa seletores em passos de 30s em vez de campos de texto: é mais rápido
/// de operar e não abre teclado — que foi justamente o que atrapalhou no
/// modal de progressão.
Future<CardioPlanResult?> showCardioEditor(
  BuildContext context, {
  required String name,
  required int runSeconds,
  required int walkSeconds,
  required int totalSeconds,
  bool startsWithRun = true,
  int warmupSeconds = 0,
  bool warmupIsRun = false,
}) {
  return showModalBottomSheet<CardioPlanResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder:
        (context) => _CardioEditor(
          name: name,
          runSeconds: runSeconds,
          walkSeconds: walkSeconds,
          totalSeconds: totalSeconds,
          startsWithRun: startsWithRun,
          warmupSeconds: warmupSeconds,
          warmupIsRun: warmupIsRun,
        ),
  );
}

class _CardioEditor extends StatefulWidget {
  const _CardioEditor({
    required this.name,
    required this.runSeconds,
    required this.walkSeconds,
    required this.totalSeconds,
    required this.startsWithRun,
    required this.warmupSeconds,
    required this.warmupIsRun,
  });

  final String name;
  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;
  final bool startsWithRun;
  final int warmupSeconds;
  final bool warmupIsRun;

  @override
  State<_CardioEditor> createState() => _CardioEditorState();
}

class _CardioEditorState extends State<_CardioEditor> {
  late int _run = widget.runSeconds;
  late int _walk = widget.walkSeconds;
  late int _total = widget.totalSeconds;
  late bool _comecaCorrendo = widget.startsWithRun;
  late int _aquecimento = widget.warmupSeconds;
  late bool _aquecimentoCorrendo = widget.warmupIsRun;

  int get _ciclo => _run + _walk;

  /// O aquecimento sai de dentro da duração total, não por cima dela.
  int get _intervalos {
    final resta = _total - _aquecimento;
    return resta < 0 ? 0 : resta;
  }

  int get _voltas => _ciclo <= 0 ? 0 : (_intervalos / _ciclo).ceil();

  /// O aquecimento nunca pode engolir a sessão inteira: deixa pelo menos um
  /// ciclo (ou 5 minutos, na corrida contínua) de treino depois dele.
  int get _aquecimentoMaximo {
    final sobra = _ciclo > 0 ? _ciclo : 300;
    final teto = _total - sobra;
    if (teto <= 0) return 0;
    return teto > 1800 ? 1800 : teto;
  }

  /// Reduz o aquecimento se um corte na duração total o deixou grande
  /// demais — senão daria para "aquecer" 20 dos 15 minutos de treino.
  void _ajustarTotal(int novo) {
    setState(() {
      _total = novo;
      if (_aquecimento > _aquecimentoMaximo) _aquecimento = _aquecimentoMaximo;
    });
  }

  String get _resumo {
    final aquecer =
        _aquecimento > 0
            ? 'Aquece ${Fmt.timer(_aquecimento)} '
                '${_aquecimentoCorrendo ? 'correndo' : 'caminhando'}, depois '
            : '';
    if (_walk <= 0) {
      return _aquecimento > 0
          ? '${aquecer}corre ${Fmt.duration(_intervalos)} direto.'
          : 'Você vai correr ${Fmt.duration(_total)} direto.';
    }
    final ordem =
        _comecaCorrendo
            ? '${Fmt.timer(_run)} correndo + ${Fmt.timer(_walk)} caminhando'
            : '${Fmt.timer(_walk)} caminhando + ${Fmt.timer(_run)} correndo';
    final voltas = '$_voltas ${_voltas == 1 ? 'volta' : 'voltas'} de $ordem';
    return _aquecimento > 0
        ? '$aquecer$voltas, até fechar ${Fmt.duration(_total)}.'
        : '${voltas[0].toUpperCase()}${voltas.substring(1)}, '
            'até fechar ${Fmt.duration(_total)}.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.name,
                    style: const TextStyle(
                      fontSize: 17,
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
            const SizedBox(height: 8),
            // O conteudo rola e os botoes ficam fixos embaixo: numa tela
            // curta (ou com a fonte grande) os seletores nao cabem todos
            // de uma vez, e perder o Salvar de vista e exatamente o que
            // atrapalhava antes no modal de progressao.
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  if (_walk > 0) ...[
                    Text(
                      'Começar por',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.directions_run, size: 18),
                          label: Text('Correndo'),
                        ),
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.directions_walk, size: 18),
                          label: Text('Caminhando'),
                        ),
                      ],
                      selected: {_comecaCorrendo},
                      onSelectionChanged:
                          (v) => setState(() => _comecaCorrendo = v.first),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _Seletor(
                    rotulo: 'Correndo',
                    icone: Icons.directions_run,
                    cor: AppColors.primary,
                    valor: _run,
                    minimo: 30,
                    maximo: 3600,
                    passo: 30,
                    aoMudar: (v) => setState(() => _run = v),
                  ),
                  const SizedBox(height: 10),
                  _Seletor(
                    rotulo: 'Caminhando',
                    icone: Icons.directions_walk,
                    cor: AppColors.secondary,
                    valor: _walk,
                    minimo: 0,
                    maximo: 1800,
                    passo: 30,
                    aoMudar: (v) => setState(() => _walk = v),
                    legendaZero: 'sem caminhada — corrida contínua',
                  ),
                  const SizedBox(height: 10),
                  _Seletor(
                    rotulo: 'Duração total',
                    icone: Icons.schedule,
                    cor: AppColors.success,
                    valor: _total,
                    minimo: 300,
                    maximo: 7200,
                    passo: 300,
                    aoMudar: _ajustarTotal,
                  ),
                  const SizedBox(height: 10),
                  _Seletor(
                    rotulo: 'Aquecimento',
                    icone: Icons.local_fire_department_outlined,
                    cor: AppColors.warning,
                    valor: _aquecimento,
                    minimo: 0,
                    maximo: _aquecimentoMaximo,
                    passo: kCardioWarmupStep,
                    aoMudar: (v) => setState(() => _aquecimento = v),
                    legendaZero: 'sem aquecimento — já começa nos intervalos',
                  ),
                  if (_aquecimento > 0) ...[
                    const SizedBox(height: 10),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.directions_walk, size: 18),
                          label: Text('Aquecer andando'),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.directions_run, size: 18),
                          label: Text('Aquecer correndo'),
                        ),
                      ],
                      selected: {_aquecimentoCorrendo},
                      onSelectionChanged:
                          (v) => setState(() => _aquecimentoCorrendo = v.first),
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
                      _resumo,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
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
                    onPressed:
                        () => Navigator.of(context).pop(
                          CardioPlanResult(
                            runSeconds: _run,
                            walkSeconds: _walk,
                            totalSeconds: _total,
                            // Faltavam estes tres: o botao Salvar montava o
                            // resultado so com os tempos, entao a ordem das
                            // fases voltava ao padrao (correndo) a cada
                            // gravacao.
                            startsWithRun: _comecaCorrendo,
                            warmupSeconds: _aquecimento,
                            warmupIsRun: _aquecimentoCorrendo,
                          ),
                        ),
                    child: const Text('Salvar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Seletor extends StatelessWidget {
  const _Seletor({
    required this.rotulo,
    required this.icone,
    required this.cor,
    required this.valor,
    required this.minimo,
    required this.maximo,
    required this.passo,
    required this.aoMudar,
    this.legendaZero,
  });

  final String rotulo;
  final IconData icone;
  final Color cor;
  final int valor;
  final int minimo;
  final int maximo;
  final int passo;
  final ValueChanged<int> aoMudar;
  final String? legendaZero;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icone, color: cor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rotulo,
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
                Text(
                  valor == 0 && legendaZero != null
                      ? legendaZero!
                      : Fmt.timer(valor),
                  style: TextStyle(
                    fontSize: valor == 0 && legendaZero != null ? 12.5 : 20,
                    fontWeight: FontWeight.bold,
                    color:
                        valor == 0 && legendaZero != null
                            ? colors.textMuted
                            : colors.text,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed:
                valor <= minimo
                    ? null
                    : () => aoMudar((valor - passo).clamp(minimo, maximo)),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed:
                valor >= maximo
                    ? null
                    : () => aoMudar((valor + passo).clamp(minimo, maximo)),
          ),
        ],
      ),
    );
  }
}

/// Valores iniciais de uma corrida nova.
const CardioPlanResult kCardioPadrao = CardioPlanResult(
  runSeconds: kCardioDefaultRun,
  walkSeconds: kCardioDefaultWalk,
  totalSeconds: kCardioDefaultTotal,
);
