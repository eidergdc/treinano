import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_scaffold.dart';
import 'providers/app_providers.dart';

class TreinanoApp extends ConsumerWidget {
  const TreinanoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final auth = ref.watch(authStateProvider);

    final theme = AppTheme.build(
      isDark: settings.isDarkMode,
      accent: settings.accentColor,
    );

    // Enquanto o Firebase nao diz se ha sessao, mostra o splash em vez de
    // montar o app e corrigir a rota depois — era o "flash" da tela de
    // login que o React dava para quem ja estava logado.
    if (auth.isLoading) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: const SplashScreen(),
      );
    }

    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Treinano',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: theme,
      // O app define o proprio claro/escuro nas Configuracoes, como no web.
      themeMode: ThemeMode.light,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);

        // O fator que o usuario escolheu nas Configuracoes do app.
        final appScale = AppTheme.scaleFor(settings.fontSize);

        // O fator do sistema (Ajustes > Tela e Brilho > Tamanho do texto).
        // 1.0 quando o aparelho esta no padrao.
        final systemScale = media.textScaler.scale(16) / 16;

        // Os dois se multiplicam.
        //
        // Antes isto era um `clamp(min: appScale, max: appScale * 1.4)`, que
        // nao aplicava nada: com o sistema em 1.0, "Pequeno" (0.85) so dizia
        // "nao desca abaixo de 0.85" — e 1.0 ja obedecia. Resultado: Pequeno
        // e Medio ficavam identicos, e so Grande surtia efeito.
        final scale = (systemScale * appScale).clamp(0.7, 2.2);

        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
