import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/app_providers.dart';
import 'services/feedback_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Formatacao de datas em pt-BR (dd/MM/yyyy, "Janeiro de 2026"...).
  await initializeDateFormatting('pt_BR');

  final startupError = await _initializeFirebase();
  if (startupError != null) {
    runApp(_StartupErrorApp(message: startupError));
    return;
  }

  final prefs = await SharedPreferences.getInstance();

  // Prepara notificacoes e sessao de audio. A permissao de notificacao e
  // pedida quando o primeiro treino comeca (ou pela tela de Configuracoes),
  // para nao abrir um alerta do sistema na cara de quem acabou de instalar.
  await NotificationService.instance.initialize();
  await FeedbackService.instance.initialize();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const TreinanoApp(),
    ),
  );
}

/// Inicializa o Firebase. Devolve `null` em caso de sucesso, ou a mensagem
/// a mostrar na tela de erro.
Future<String?> _initializeFirebase() async {
  // No Android, quando o app ainda nao foi registrado no console, o
  // `appId` em firebase_options.dart e um placeholder. Nesse caso tentamos
  // a inicializacao nativa, que le o `google-services.json` se ele existir.
  final useNativeConfig =
      !kIsWeb && Platform.isAndroid && DefaultFirebaseOptions.androidPending;

  try {
    if (useNativeConfig) {
      await Firebase.initializeApp();
    } else {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    return null;
  } catch (error) {
    debugPrint('Falha ao inicializar o Firebase: $error');

    if (useNativeConfig) {
      return 'O app Android ainda não foi registrado no projeto Firebase '
          '"treinano".\n\n'
          'Para resolver, faça uma das duas:\n\n'
          '1) Rode "flutterfire configure" na pasta treinano_app; ou\n'
          '2) No console do Firebase, adicione um app Android com o pacote '
          'com.treinano.app, baixe o google-services.json e coloque em '
          'android/app/.\n\n'
          'Veja a seção "Configurar o Android" no README.';
    }

    return 'Não foi possível conectar ao Firebase.\n\n'
        'Verifique sua conexão com a internet e abra o app novamente.';
  }
}

/// Tela mostrada quando nem o Firebase sobe — melhor que uma tela preta.
class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 56, color: Color(0xFFFF4500)),
                const SizedBox(height: 20),
                const Text(
                  'Treinano não conseguiu iniciar',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  textAlign: TextAlign.left,
                  style: const TextStyle(height: 1.5, fontSize: 13.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
