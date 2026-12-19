import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/exercise.dart';
import '../../data/models/user_exercise.dart';
import '../../data/repositories/storage_repository.dart';
import '../workout/cardio_editor.dart';
import '../../providers/app_providers.dart';

/// Dados devolvidos pelo formulario.
class ExerciseFormResult {
  const ExerciseFormResult({
    required this.name,
    required this.category,
    required this.description,
    required this.imageUrl,
    required this.videoUrl,
    required this.weight,
    required this.sets,
    required this.reps,
    required this.weightUnit,
    this.kind = ExerciseKind.strength,
    this.runSeconds = kCardioDefaultRun,
    this.walkSeconds = kCardioDefaultWalk,
    this.totalSeconds = kCardioDefaultTotal,
    this.startsWithRun = true,
    this.warmupSeconds = 0,
    this.warmupIsRun = false,
  });

  final String name;
  final String category;
  final String description;
  final String imageUrl;
  final String videoUrl;
  final double weight;
  final int sets;
  final int reps;
  final String weightUnit;

  final ExerciseKind kind;
  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;
  final bool startsWithRun;
  final int warmupSeconds;
  final bool warmupIsRun;

  bool get isCardio => kind == ExerciseKind.cardio;
}

/// Formulario de criacao / edicao de exercicio.
///
/// Reune num lugar so o que no React estava dividido entre o modal de
/// "Criar Novo Exercício" (Exercises.jsx) e as duas abas do modal de edicao
/// (ExerciseDetail.jsx).
Future<ExerciseFormResult?> showExerciseForm(
  BuildContext context, {
  String title = 'Novo exercício',
  Exercise? exercise,
  double weight = 0,
  int sets = 3,
  int reps = 8,
  String weightUnit = 'lbs',
  bool showTrainingFields = true,
  int runSeconds = kCardioDefaultRun,
  int walkSeconds = kCardioDefaultWalk,
  int totalSeconds = kCardioDefaultTotal,
  bool startsWithRun = true,
  int warmupSeconds = 0,
  bool warmupIsRun = false,
  bool allowKindChange = true,
}) {
  return showModalBottomSheet<ExerciseFormResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder:
        (context) => _ExerciseFormSheet(
          title: title,
          exercise: exercise,
          weight: weight,
          sets: sets,
          reps: reps,
          weightUnit: weightUnit,
          showTrainingFields: showTrainingFields,
          runSeconds: runSeconds,
          walkSeconds: walkSeconds,
          totalSeconds: totalSeconds,
          startsWithRun: startsWithRun,
          warmupSeconds: warmupSeconds,
          warmupIsRun: warmupIsRun,
          allowKindChange: allowKindChange,
        ),
  );
}

class _ExerciseFormSheet extends ConsumerStatefulWidget {
  const _ExerciseFormSheet({
    required this.title,
    required this.exercise,
    required this.weight,
    required this.sets,
    required this.reps,
    required this.weightUnit,
    required this.showTrainingFields,
    required this.runSeconds,
    required this.walkSeconds,
    required this.totalSeconds,
    required this.startsWithRun,
    required this.warmupSeconds,
    required this.warmupIsRun,
    required this.allowKindChange,
  });

  final String title;
  final Exercise? exercise;
  final double weight;
  final int sets;
  final int reps;
  final String weightUnit;
  final bool showTrainingFields;
  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;
  final bool startsWithRun;
  final int warmupSeconds;
  final bool warmupIsRun;
  final bool allowKindChange;

  @override
  ConsumerState<_ExerciseFormSheet> createState() => _ExerciseFormSheetState();
}

class _ExerciseFormSheetState extends ConsumerState<_ExerciseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.exercise?.name ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.exercise?.description ?? '',
  );
  late final TextEditingController _video = TextEditingController(
    text: widget.exercise?.videoUrl ?? '',
  );
  late final TextEditingController _weight = TextEditingController(
    text: widget.weight == 0 ? '' : widget.weight.toString(),
  );
  late final TextEditingController _sets = TextEditingController(
    text: widget.sets.toString(),
  );
  late final TextEditingController _reps = TextEditingController(
    text: widget.reps.toString(),
  );

  late String? _category = widget.exercise?.category;
  late String _unit = widget.weightUnit;
  late ExerciseKind _kind = widget.exercise?.kind ?? ExerciseKind.strength;
  late int _run = widget.runSeconds;
  late int _walk = widget.walkSeconds;
  late int _total = widget.totalSeconds;
  late bool _comecaCorrendo = widget.startsWithRun;
  late int _aquecimento = widget.warmupSeconds;
  late bool _aquecimentoCorrendo = widget.warmupIsRun;

  bool get _isCardio => _kind == ExerciseKind.cardio;
  late String _imageUrl = widget.exercise?.imageUrl ?? '';
  bool _uploading = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _video.dispose();
    _weight.dispose();
    _sets.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Escolher da galeria'),
                  onTap: () => Navigator.of(context).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Tirar foto'),
                  onTap: () => Navigator.of(context).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
    );
    if (source == null) return;

    final storage = ref.read(storageRepositoryProvider);
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    File? file;
    try {
      file = await storage.pickImage(source: source);
    } catch (_) {
      if (mounted) {
        AppMessenger.error(
          context,
          'Não foi possível acessar as imagens. Verifique as permissões.',
        );
      }
      return;
    }
    if (file == null) return;

    setState(() => _uploading = true);
    try {
      final url = await storage.uploadImage(
        uid: uid,
        file: file,
        folder: 'exercises',
      );
      if (mounted) setState(() => _imageUrl = url);
    } catch (_) {
      if (mounted) AppMessenger.error(context, 'Falha ao enviar a imagem.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _submit() {
    // Na corrida os campos de carga nem aparecem, entao nao entram na
    // validacao do formulario.
    if (!_isCardio && !(_formKey.currentState?.validate() ?? false)) return;
    if (_isCardio && (_name.text.trim().isEmpty)) {
      AppMessenger.error(context, 'Informe o nome');
      return;
    }
    if (_category == null) {
      AppMessenger.error(context, 'Escolha uma categoria');
      return;
    }

    Navigator.of(context).pop(
      ExerciseFormResult(
        kind: _kind,
        runSeconds: _run,
        walkSeconds: _walk,
        totalSeconds: _total,
        startsWithRun: _comecaCorrendo,
        warmupSeconds: _aquecimento,
        warmupIsRun: _aquecimentoCorrendo,
        name: _name.text.trim(),
        category: _category!,
        description: _description.text.trim(),
        imageUrl: _imageUrl,
        videoUrl: normalizeVideoUrl(_video.text),
        weight: double.tryParse(_weight.text.replaceAll(',', '.')) ?? 0,
        sets: int.tryParse(_sets.text) ?? 3,
        reps: int.tryParse(_reps.text) ?? 8,
        weightUnit: _unit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.96,
      minChildSize: 0.6,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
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
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottomInset),
                  children: [
                    _ImageField(
                      imageUrl: _imageUrl,
                      uploading: _uploading,
                      onPick: _pickImage,
                      onClear: () => setState(() => _imageUrl = ''),
                    ),
                    const SizedBox(height: 18),
                    if (widget.allowKindChange) ...[
                      Text(
                        'Tipo de exercício',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<ExerciseKind>(
                        segments: const [
                          ButtonSegment(
                            value: ExerciseKind.strength,
                            icon: Icon(Icons.fitness_center, size: 18),
                            label: Text('Musculação'),
                          ),
                          ButtonSegment(
                            value: ExerciseKind.cardio,
                            icon: Icon(Icons.directions_run, size: 18),
                            label: Text('Corrida'),
                          ),
                        ],
                        selected: {_kind},
                        onSelectionChanged:
                            (v) => setState(() {
                              _kind = v.first;
                              // Corrida cai naturalmente na categoria Cardio.
                              if (_isCardio) _category ??= 'Cardio';
                            }),
                      ),
                      const SizedBox(height: 18),
                    ],
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Nome do exercício *',
                        hintText: 'Ex: Supino reto',
                      ),
                      validator:
                          (value) =>
                              (value ?? '').trim().isEmpty
                                  ? 'Informe o nome'
                                  : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Grupo muscular *',
                      ),
                      items: [
                        for (final category in kExerciseCategories)
                          DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                      ],
                      onChanged: (value) => setState(() => _category = value),
                      validator:
                          (value) =>
                              value == null ? 'Escolha uma categoria' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Descrição',
                        hintText: 'Observações sobre a execução',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _video,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Vídeo (YouTube)',
                        hintText: 'Cole o link do YouTube',
                        prefixIcon: Icon(Icons.play_circle_outline),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        'Aceita youtube.com/watch?v=..., youtu.be/... e shorts.',
                        style: TextStyle(fontSize: 11, color: colors.textMuted),
                      ),
                    ),
                    if (widget.showTrainingFields && _isCardio) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Intervalos',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Você alterna corrida e caminhada até fechar a '
                        'duração total, com um aquecimento opcional no '
                        'começo. A cada 10 treinos, 30 segundos migram da '
                        'caminhada para a corrida.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _CardioResumo(
                        runSeconds: _run,
                        walkSeconds: _walk,
                        totalSeconds: _total,
                        startsWithRun: _comecaCorrendo,
                        warmupSeconds: _aquecimento,
                        warmupIsRun: _aquecimentoCorrendo,
                        onEditar: () async {
                          final r = await showCardioEditor(
                            context,
                            name:
                                _name.text.trim().isEmpty
                                    ? 'Corrida'
                                    : _name.text.trim(),
                            runSeconds: _run,
                            walkSeconds: _walk,
                            totalSeconds: _total,
                            startsWithRun: _comecaCorrendo,
                            warmupSeconds: _aquecimento,
                            warmupIsRun: _aquecimentoCorrendo,
                          );
                          if (r == null) return;
                          setState(() {
                            _run = r.runSeconds;
                            _walk = r.walkSeconds;
                            _total = r.totalSeconds;
                            _comecaCorrendo = r.startsWithRun;
                            _aquecimento = r.warmupSeconds;
                            _aquecimentoCorrendo = r.warmupIsRun;
                          });
                        },
                      ),
                    ],
                    if (widget.showTrainingFields && !_isCardio) ...[
                      const SizedBox(height: 22),
                      Text(
                        'Dados de treino',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _weight,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Peso inicial *',
                                hintText: '0',
                              ),
                              validator: (value) {
                                final text =
                                    (value ?? '').replaceAll(',', '.').trim();
                                if (text.isEmpty) return 'Informe o peso';
                                final parsed = double.tryParse(text);
                                if (parsed == null || parsed < 0) {
                                  return 'Peso inválido';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              initialValue: _unit,
                              decoration: const InputDecoration(
                                labelText: 'Unidade',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'lbs',
                                  child: Text('lbs'),
                                ),
                                DropdownMenuItem(
                                  value: 'kg',
                                  child: Text('kg'),
                                ),
                              ],
                              onChanged:
                                  (value) =>
                                      setState(() => _unit = value ?? 'lbs'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _sets,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Séries',
                              ),
                              validator: (value) {
                                final parsed = int.tryParse(value ?? '');
                                if (parsed == null ||
                                    parsed < 1 ||
                                    parsed > 20) {
                                  return '1 a 20';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _reps,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Repetições',
                              ),
                              validator: (value) {
                                final parsed = int.tryParse(value ?? '');
                                if (parsed == null ||
                                    parsed < 1 ||
                                    parsed > 50) {
                                  return '1 a 50';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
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
                      child: FilledButton(
                        onPressed: _uploading ? null : _submit,
                        child: const Text('Salvar'),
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
}

class _ImageField extends StatelessWidget {
  const _ImageField({
    required this.imageUrl,
    required this.uploading,
    required this.onPick,
    required this.onClear,
  });

  final String imageUrl;
  final bool uploading;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (uploading) {
      return Container(
        height: 160,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const CircularProgressIndicator(strokeWidth: 2.5),
      );
    }

    if (imageUrl.isNotEmpty) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              imageUrl,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder:
                  (_, __, ___) => Container(
                    height: 160,
                    color: colors.surface,
                    alignment: Alignment.center,
                    child: Icon(Icons.broken_image, color: colors.textMuted),
                  ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 18),
                onPressed: onClear,
              ),
            ),
          ),
        ],
      );
    }

    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 160,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.border,
            style: BorderStyle.solid,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_outlined, size: 32, color: colors.accent),
            const SizedBox(height: 8),
            Text('Adicionar imagem', style: TextStyle(color: colors.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// Resumo dos tempos da corrida, com atalho para ajustar.
class _CardioResumo extends StatelessWidget {
  const _CardioResumo({
    required this.runSeconds,
    required this.walkSeconds,
    required this.totalSeconds,
    required this.startsWithRun,
    required this.warmupSeconds,
    required this.warmupIsRun,
    required this.onEditar,
  });

  final int runSeconds;
  final int walkSeconds;
  final int totalSeconds;
  final bool startsWithRun;
  final int warmupSeconds;
  final bool warmupIsRun;
  final VoidCallback onEditar;

  String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final continua = walkSeconds <= 0;

    return InkWell(
      onTap: onEditar,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    continua
                        ? 'Corrida contínua'
                        : startsWithRun
                        ? '${_mmss(runSeconds)} correndo · '
                            '${_mmss(walkSeconds)} andando'
                        : '${_mmss(walkSeconds)} andando · '
                            '${_mmss(runSeconds)} correndo',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'durante ${Fmt.minutes(totalSeconds)}',
                    style: TextStyle(fontSize: 12, color: colors.textMuted),
                  ),
                  if (warmupSeconds > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      'aquecendo ${_mmss(warmupSeconds)} '
                      '${warmupIsRun ? 'correndo' : 'caminhando'}',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.tune, color: colors.accent),
          ],
        ),
      ),
    );
  }
}
