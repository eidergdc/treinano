import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_utils.dart';

/// O que o exercicio mede.
///
/// Documentos antigos nao tem o campo `kind`; eles sao lidos como
/// [ExerciseKind.strength], que e como o app sempre funcionou.
enum ExerciseKind {
  /// Carga, series e repeticoes.
  strength,

  /// Corrida/caminhada em intervalos, medida em tempo.
  cardio;

  static ExerciseKind parse(String? value) => switch (value) {
    'cardio' => ExerciseKind.cardio,
    _ => ExerciseKind.strength,
  };

  String get wire => name;
}

/// Documento da colecao `exercises` — a definicao do exercicio em si
/// (nome, grupo muscular, midia). Compartilhado entre usuarios via
/// `user_exercises`.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.category,
    this.description = '',
    this.imageUrl = '',
    this.videoUrl = '',
    this.isCustom = true,
    this.kind = ExerciseKind.strength,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String name;
  final String category;
  final String description;

  /// No banco antigo esse campo aparece como `imageUrl` (criacao via app) e
  /// como `image_url` (registros mais antigos / importados).
  final String imageUrl;
  final String videoUrl;
  final bool isCustom;
  final ExerciseKind kind;
  final String? createdBy;
  final DateTime? createdAt;

  bool get hasImage => imageUrl.isNotEmpty;
  bool get hasVideo => videoUrl.isNotEmpty;
  bool get isCardio => kind == ExerciseKind.cardio;

  factory Exercise.fromMap(String id, Map<String, dynamic> data) {
    return Exercise(
      id: id,
      name: Fs.str(data, ['name', 'nome']) ?? 'Exercicio',
      category: Fs.str(data, ['category', 'categoria']) ?? 'Outro',
      description: Fs.str(data, ['description', 'descricao']) ?? '',
      imageUrl: Fs.str(data, ['imageUrl', 'image_url']) ?? '',
      videoUrl: Fs.str(data, ['videoUrl', 'video_url']) ?? '',
      isCustom: Fs.boolean(data, ['isCustom', 'is_custom']) ?? true,
      kind: ExerciseKind.parse(Fs.str(data, ['kind', 'type'])),
      createdBy: Fs.str(data, ['createdBy', 'created_by', 'userId', 'user_id']),
      createdAt: Fs.date(data, ['createdAt', 'created_at']),
    );
  }

  factory Exercise.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Exercise.fromMap(doc.id, doc.data() ?? const {});

  /// Escrita canonica em camelCase. As chaves `snake_case` legadas sao
  /// removidas do documento para que ele pare de ter duas verdades.
  Map<String, dynamic> toMap({bool includeCreatedAt = false}) => {
    'name': name,
    'category': category,
    'description': description,
    'imageUrl': imageUrl,
    'videoUrl': videoUrl,
    'isCustom': isCustom,
    'kind': kind.wire,
    if (createdBy != null) 'createdBy': createdBy,
    if (includeCreatedAt) 'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
    // Limpa as grafias antigas para evitar divergencia futura.
    'image_url': FieldValue.delete(),
    'video_url': FieldValue.delete(),
  };

  Exercise copyWith({
    String? name,
    String? category,
    String? description,
    String? imageUrl,
    String? videoUrl,
    ExerciseKind? kind,
  }) {
    return Exercise(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      isCustom: isCustom,
      kind: kind ?? this.kind,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }

  /// Snapshot leve guardado dentro de `workout_history`, para que o
  /// historico continue legivel mesmo que o exercicio seja apagado depois.
  Map<String, dynamic> toEmbeddedMap() => {
    'id': id,
    'name': name,
    'category': category,
    'description': description,
    'imageUrl': imageUrl,
    'videoUrl': videoUrl,
    'kind': kind.wire,
  };
}

/// Os 12 grupos musculares do app, na mesma ordem do React.
const List<String> kExerciseCategories = [
  'Peito',
  'Costas',
  'Pernas',
  'Ombros',
  'Bíceps',
  'Tríceps',
  'Antebraço',
  'Abdômen',
  'Glúteos',
  'Panturrilha',
  'Cardio',
  'Outro',
];
