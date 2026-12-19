import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/models/user_exercise.dart';
import '../data/models/user_profile.dart';
import '../data/models/workout.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/exercise_repository.dart';
import '../data/repositories/storage_repository.dart';
import '../data/repositories/workout_repository.dart';
import '../services/feedback_service.dart';
import '../services/notification_service.dart';
import '../services/settings_service.dart';

/// Preenchido em `main()` antes de rodar o app.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('sharedPreferencesProvider não inicializado'),
);

final settingsServiceProvider = Provider<SettingsService>(
  (ref) => SettingsService(ref.watch(sharedPreferencesProvider)),
);

// --------------------------------------------------------------------------
// Preferencias
// --------------------------------------------------------------------------

class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._service) : super(_service.load()) {
    FeedbackService.instance.updateSettings(state);
    _applyWakelock();
  }

  final SettingsService _service;

  Future<void> update(AppSettings settings) async {
    state = settings;
    FeedbackService.instance.updateSettings(settings);
    await _service.save(settings);
    await _applyWakelock();
  }

  Future<void> reset() async {
    await _service.reset();
    state = _service.load();
    FeedbackService.instance.updateSettings(state);
    await _applyWakelock();
  }

  Future<void> _applyWakelock() async {
    try {
      await WakelockPlus.toggle(enable: state.keepScreenOn);
    } catch (_) {
      // Plataforma sem suporte — ignorar.
    }
  }
}

final settingsProvider = StateNotifierProvider<SettingsController, AppSettings>(
  (ref) => SettingsController(ref.watch(settingsServiceProvider)),
);

// --------------------------------------------------------------------------
// Repositorios
// --------------------------------------------------------------------------

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(),
);

final exerciseRepositoryProvider = Provider<ExerciseRepository>(
  (ref) => ExerciseRepository(),
);

final workoutRepositoryProvider = Provider<WorkoutRepository>(
  (ref) => WorkoutRepository(),
);

final storageRepositoryProvider = Provider<StorageRepository>(
  (ref) => StorageRepository(),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);

// --------------------------------------------------------------------------
// Sessao
// --------------------------------------------------------------------------

/// Estado de autenticacao. O router so decide para onde ir depois do
/// primeiro evento deste stream — e por isso que o app nao "pisca" a tela
/// de login para quem ja esta logado, como acontecia no React.
final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final currentUserProvider = Provider<User?>(
  (ref) => ref.watch(authStateProvider).value,
);

final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(currentUserProvider)?.uid,
);

/// Perfil do usuario logado, em tempo real.
final profileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchProfile(uid);
});

// --------------------------------------------------------------------------
// Dados de treino
// --------------------------------------------------------------------------

final userExercisesProvider = StreamProvider<List<UserExercise>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(exerciseRepositoryProvider).watchUserExercises(uid);
});

final workoutHistoryProvider = StreamProvider<List<WorkoutSession>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(workoutRepositoryProvider).watchHistory(uid);
});

/// Um exercicio especifico do usuario, pelo id do documento
/// `user_exercises` (usado pela tela de detalhe).
final userExerciseProvider = Provider.family<UserExercise?, String>((ref, id) {
  final exercises = ref.watch(userExercisesProvider).value ?? const [];
  for (final exercise in exercises) {
    if (exercise.id == id) return exercise;
  }
  return null;
});

/// Tempos de descanso vindos do perfil, com os mesmos defaults do React
/// (45s entre series, 90s entre exercicios).
final restTimesProvider = Provider<({int betweenSets, int betweenExercises})>((
  ref,
) {
  final profile = ref.watch(profileProvider).value;
  return (
    betweenSets: profile?.restTimeBetweenSets ?? 45,
    betweenExercises: profile?.restTimeBetweenExercises ?? 90,
  );
});
