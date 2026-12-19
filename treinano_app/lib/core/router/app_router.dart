import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/achievements/achievements_page.dart';
import '../../features/analytics/analytics_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/dashboard/dashboard_page.dart';
import '../../features/exercises/exercise_detail_page.dart';
import '../../features/exercises/exercises_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/shell/app_shell.dart';
import '../../features/workout/workout_page.dart';
import '../../providers/app_providers.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final _shellKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// Converte um provider do Riverpod em `Listenable` para o go_router
/// reavaliar o `redirect` quando o estado de autenticacao muda.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(this._ref) {
    _ref.listen(authStateProvider, (_, __) => notifyListeners());
  }
  final Ref _ref;
}

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = _AuthListenable(ref);
  ref.onDispose(listenable.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/dashboard',
    refreshListenable: listenable,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);

      // Enquanto o Firebase nao devolve o primeiro evento, ninguem e
      // redirecionado — e o que evita o "flash" da tela de login que o
      // app React mostrava para quem ja estava autenticado.
      if (auth.isLoading) return null;

      final loggedIn = auth.value != null;
      final location = state.matchedLocation;
      final isAuthRoute = location == '/login' || location == '/register';

      if (!loggedIn && !isAuthRoute) return '/login';
      if (loggedIn && isAuthRoute) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => const RegisterPage(),
      ),
      ShellRoute(
        navigatorKey: _shellKey,
        builder:
            (context, state, child) =>
                AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            name: 'dashboard',
            pageBuilder:
                (context, state) =>
                    const NoTransitionPage(child: DashboardPage()),
          ),
          GoRoute(
            path: '/exercises',
            name: 'exercises',
            pageBuilder:
                (context, state) =>
                    const NoTransitionPage(child: ExercisesPage()),
          ),
          GoRoute(
            path: '/workout',
            name: 'workout',
            pageBuilder:
                (context, state) =>
                    const NoTransitionPage(child: WorkoutPage()),
          ),
          GoRoute(
            path: '/analytics',
            name: 'analytics',
            pageBuilder:
                (context, state) =>
                    const NoTransitionPage(child: AnalyticsPage()),
          ),
          GoRoute(
            path: '/profile',
            name: 'profile',
            pageBuilder:
                (context, state) =>
                    const NoTransitionPage(child: ProfilePage()),
          ),
        ],
      ),
      GoRoute(
        path: '/exercises/:id',
        name: 'exerciseDetail',
        parentNavigatorKey: _rootKey,
        builder:
            (context, state) =>
                ExerciseDetailPage(userExerciseId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/achievements',
        name: 'achievements',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const AchievementsPage(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const SettingsPage(),
      ),
    ],
    errorBuilder:
        (context, state) => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.explore_off, size: 48),
                const SizedBox(height: 12),
                const Text('Página não encontrada'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go('/dashboard'),
                  child: const Text('Voltar ao início'),
                ),
              ],
            ),
          ),
        ),
  );
});
