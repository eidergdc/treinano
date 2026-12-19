import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_utils.dart';

/// Documento da colecao `profiles` — os mesmos campos que o app React
/// gravava (ele usava `snake_case` aqui, entao a escrita mantem `snake_case`
/// para nao duplicar dados ja existentes; a leitura aceita as duas grafias).
class UserProfile {
  const UserProfile({
    required this.id,
    this.username = '',
    this.email = '',
    this.avatarUrl = '',
    this.height,
    this.weight,
    this.targetWeight,
    this.age,
    this.goal,
    this.experienceLevel,
    this.trainingTime,
    this.preferredTime,
    this.favoriteExercises = const [],
    this.motivation,
    this.weeklyGoal = 3,
    this.bio,
    this.restTimeBetweenSets = 45,
    this.restTimeBetweenExercises = 90,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String username;
  final String email;
  final String avatarUrl;

  final double? height;
  final double? weight;
  final double? targetWeight;
  final int? age;

  final String? goal;
  final String? experienceLevel;
  final String? trainingTime;
  final String? preferredTime;
  final List<String> favoriteExercises;
  final String? motivation;
  final int weeklyGoal;
  final String? bio;

  /// Descanso em segundos. Defaults identicos ao workoutStore do React.
  final int restTimeBetweenSets;
  final int restTimeBetweenExercises;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.empty(String id, {String email = ''}) =>
      UserProfile(id: id, email: email);

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      UserProfile.fromMap(doc.id, doc.data() ?? const {});

  factory UserProfile.fromMap(String id, Map<String, dynamic> data) {
    return UserProfile(
      id: id,
      username: Fs.str(data, ['username', 'name', 'displayName']) ?? '',
      email: Fs.str(data, ['email']) ?? '',
      avatarUrl: Fs.str(data, ['avatar_url', 'avatarUrl']) ?? '',
      height: Fs.number(data, ['height', 'altura']),
      weight: Fs.number(data, ['weight', 'peso']),
      targetWeight: Fs.number(data, ['target_weight', 'targetWeight']),
      age: Fs.integer(data, ['age', 'idade']),
      goal: Fs.str(data, ['goal', 'objetivo']),
      experienceLevel: Fs.str(data, ['experience_level', 'experienceLevel']),
      trainingTime: Fs.str(data, ['training_time', 'trainingTime']),
      preferredTime: Fs.str(data, ['preferred_time', 'preferredTime']),
      favoriteExercises: Fs.stringList(data, [
        'favorite_exercises',
        'favoriteExercises',
      ]),
      motivation: Fs.str(data, ['motivation', 'motivacao']),
      weeklyGoal: Fs.integer(data, ['weekly_goal', 'weeklyGoal']) ?? 3,
      bio: Fs.str(data, ['bio']),
      restTimeBetweenSets:
          Fs.integer(data, ['restTimeBetweenSets', 'rest_time_between_sets']) ??
          45,
      restTimeBetweenExercises:
          Fs.integer(data, [
            'restTimeBetweenExercises',
            'rest_time_between_exercises',
          ]) ??
          90,
      createdAt: Fs.date(data, ['created_at', 'createdAt']),
      updatedAt: Fs.date(data, ['updated_at', 'updatedAt']),
    );
  }

  /// Documento inicial criado no cadastro — mesmas chaves que o
  /// `signUp` do firebaseAuthStore gravava.
  Map<String, dynamic> toCreateMap() => {
    'id': id,
    'username': username,
    'email': email,
    'avatar_url': avatarUrl,
    'level': 1,
    'experience': 0,
    'total_workouts': 0,
    'total_exercises': 0,
    'total_weight_lifted': 0,
    'streak_days': 0,
    'weekly_goal': weeklyGoal,
    'restTimeBetweenSets': restTimeBetweenSets,
    'restTimeBetweenExercises': restTimeBetweenExercises,
    'created_at': FieldValue.serverTimestamp(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toUpdateMap() => {
    'username': username,
    'avatar_url': avatarUrl,
    'height': height,
    'weight': weight,
    'target_weight': targetWeight,
    'age': age,
    'goal': goal,
    'experience_level': experienceLevel,
    'training_time': trainingTime,
    'preferred_time': preferredTime,
    'favorite_exercises': favoriteExercises,
    'motivation': motivation,
    'weekly_goal': weeklyGoal,
    'bio': bio,
    'updated_at': FieldValue.serverTimestamp(),
  };

  UserProfile copyWith({
    String? username,
    String? email,
    String? avatarUrl,
    double? height,
    double? weight,
    double? targetWeight,
    int? age,
    String? goal,
    String? experienceLevel,
    String? trainingTime,
    String? preferredTime,
    List<String>? favoriteExercises,
    String? motivation,
    int? weeklyGoal,
    String? bio,
    int? restTimeBetweenSets,
    int? restTimeBetweenExercises,
    bool clearNumbers = false,
  }) {
    return UserProfile(
      id: id,
      username: username ?? this.username,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      height: clearNumbers ? height : (height ?? this.height),
      weight: clearNumbers ? weight : (weight ?? this.weight),
      targetWeight:
          clearNumbers ? targetWeight : (targetWeight ?? this.targetWeight),
      age: clearNumbers ? age : (age ?? this.age),
      goal: goal ?? this.goal,
      experienceLevel: experienceLevel ?? this.experienceLevel,
      trainingTime: trainingTime ?? this.trainingTime,
      preferredTime: preferredTime ?? this.preferredTime,
      favoriteExercises: favoriteExercises ?? this.favoriteExercises,
      motivation: motivation ?? this.motivation,
      weeklyGoal: weeklyGoal ?? this.weeklyGoal,
      bio: bio ?? this.bio,
      restTimeBetweenSets: restTimeBetweenSets ?? this.restTimeBetweenSets,
      restTimeBetweenExercises:
          restTimeBetweenExercises ?? this.restTimeBetweenExercises,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

/// Rotulos legiveis para os campos de selecao do perfil, iguais aos
/// `<option>` do Profile.jsx.
class ProfileOptions {
  const ProfileOptions._();

  static const Map<String, String> goals = {
    'ganhar_massa': 'Ganhar Massa Muscular',
    'perder_peso': 'Perder Peso',
    'definir': 'Definir Músculos',
    'forca': 'Ganhar Força',
    'resistencia': 'Melhorar Resistência',
    'saude': 'Manter Saúde',
    'reabilitacao': 'Reabilitação',
  };

  static const Map<String, String> experienceLevels = {
    'iniciante': 'Iniciante (0-6 meses)',
    'intermediario': 'Intermediário (6 meses - 2 anos)',
    'avancado': 'Avançado (2+ anos)',
    'expert': 'Expert (5+ anos)',
  };

  static const Map<String, String> trainingTimes = {
    'menos_3_meses': 'Menos de 3 meses',
    '3_6_meses': '3-6 meses',
    '6_12_meses': '6 meses - 1 ano',
    '1_2_anos': '1-2 anos',
    '2_5_anos': '2-5 anos',
    'mais_5_anos': 'Mais de 5 anos',
  };

  /// Opcoes de descanso entre series (segundos).
  static const Map<int, String> restBetweenSets = {
    30: '30 segundos',
    45: '45 segundos',
    60: '1 minuto',
    90: '1 minuto e 30 segundos',
  };

  /// Opcoes de descanso entre exercicios (segundos).
  static const Map<int, String> restBetweenExercises = {
    60: '1 minuto',
    90: '1 minuto e 30 segundos',
    120: '2 minutos',
    180: '3 minutos',
  };
}
