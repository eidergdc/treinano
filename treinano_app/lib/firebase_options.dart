import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Configuracao do projeto Firebase "treinano" — o MESMO projeto usado pelo
/// app React/Capacitor, para que login, exercicios e historico continuem
/// exatamente onde estao.
///
/// iOS e Web ja estao preenchidos a partir de `src/firebase.js` e do arquivo
/// `GoogleService-Info (1).plist` do projeto antigo.
///
/// ANDROID ainda nao existe no console do Firebase (o app antigo so foi
/// publicado para iOS). Veja o README, secao "Configurar o Android", para os
/// dois caminhos possiveis — leva menos de dois minutos.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Treinano roda apenas em iOS e Android.');
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCEPwdLuizj53pImFd0DefpSHq-bYQzqdI',
    appId: '1:805170449396:web:ec5e6cca4456819be2c7a1',
    messagingSenderId: '805170449396',
    projectId: 'treinano',
    authDomain: 'treinano.firebaseapp.com',
    storageBucket: 'treinano.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAwvyWCXIF--AC90ZUfAkWbwMorjb06JL4',
    appId: '1:805170449396:ios:2ec7ba6df9353386e2c7a1',
    messagingSenderId: '805170449396',
    projectId: 'treinano',
    storageBucket: 'treinano.firebasestorage.app',
    iosBundleId: 'com.treinano.app',
  );

  /// TODO(eider): registrar o app Android no console do Firebase (projeto
  /// "treinano", package `com.treinano.app`) e colar aqui o `appId` gerado,
  /// OU simplesmente rodar `flutterfire configure` que este arquivo e
  /// reescrito sozinho. Enquanto o appId for o placeholder abaixo, o app
  /// avisa na inicializacao em vez de quebrar com um erro obscuro.
  static const String _androidAppIdPlaceholder =
      '1:805170449396:android:PREENCHER';

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCEPwdLuizj53pImFd0DefpSHq-bYQzqdI',
    appId: _androidAppIdPlaceholder,
    messagingSenderId: '805170449396',
    projectId: 'treinano',
    storageBucket: 'treinano.firebasestorage.app',
  );

  /// `true` quando o Android ainda nao foi registrado no console.
  static bool get androidPending => android.appId == _androidAppIdPlaceholder;
}
