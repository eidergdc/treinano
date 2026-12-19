import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/user_profile.dart';

/// Mensagens de erro em portugues, iguais as do `firebaseAuthStore`.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;

  factory AuthFailure.fromCode(String code, [String? fallback]) {
    final message = switch (code) {
      'user-not-found' => 'Usuário não encontrado',
      'wrong-password' => 'Senha incorreta',
      'invalid-credential' => 'E-mail ou senha incorretos',
      'invalid-email' => 'E-mail inválido',
      'user-disabled' => 'Esta conta foi desativada',
      'too-many-requests' => 'Muitas tentativas. Tente novamente mais tarde',
      'email-already-in-use' => 'Este e-mail já está em uso',
      'weak-password' => 'A senha deve ter pelo menos 6 caracteres',
      'network-request-failed' =>
        'Sem conexão. Verifique sua internet e tente de novo',
      'requires-recent-login' =>
        'Por segurança, entre novamente antes de fazer essa alteração',
      _ => fallback ?? 'Não foi possível concluir. Tente novamente.',
    };
    return AuthFailure(message);
  }
}

class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  User? get currentUser => _auth.currentUser;

  /// Emite o usuario sempre que o estado de autenticacao muda.
  ///
  /// No React o `initialize()` marcava `initialized: true` antes do primeiro
  /// callback chegar, o que podia empurrar um usuario logado para a tela de
  /// login. Aqui o router simplesmente espera o primeiro evento do stream.
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  DocumentReference<Map<String, dynamic>> _profileRef(String uid) =>
      _db.collection('profiles').doc(uid);

  /// Perfil em tempo real. Se o documento nao existir (conta antiga criada
  /// antes do perfil passar a ser obrigatorio), devolve um perfil vazio com
  /// o e-mail do Auth em vez de nulo.
  Stream<UserProfile> watchProfile(String uid) {
    return _profileRef(uid).snapshots().map((doc) {
      if (!doc.exists) {
        return UserProfile.empty(uid, email: _auth.currentUser?.email ?? '');
      }
      final profile = UserProfile.fromDoc(doc);
      if (profile.username.isEmpty) {
        return profile.copyWith(
          username: _auth.currentUser?.displayName ?? '',
          email:
              profile.email.isEmpty
                  ? (_auth.currentUser?.email ?? '')
                  : profile.email,
        );
      }
      return profile;
    });
  }

  Future<UserProfile> fetchProfile(String uid) async {
    final doc = await _profileRef(uid).get();
    if (!doc.exists) {
      return UserProfile.empty(uid, email: _auth.currentUser?.email ?? '');
    }
    return UserProfile.fromDoc(doc);
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code, e.message);
    }
  }

  Future<UserCredential> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      await user.updateDisplayName(name.trim());

      await _profileRef(user.uid).set(
        UserProfile(
          id: user.uid,
          username: name.trim(),
          email: user.email ?? email.trim(),
        ).toCreateMap(),
      );

      return credential;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code, e.message);
    }
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code, e.message);
    }
  }

  /// Grava o perfil. Usa `set(merge: true)` para funcionar tanto quando o
  /// documento existe quanto quando foi perdido — o React precisava de tres
  /// idas ao banco (getDoc, depois updateDoc ou setDoc) para o mesmo efeito.
  Future<void> updateProfile(UserProfile profile) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('Usuário não autenticado');
    }

    if (profile.username.isNotEmpty && profile.username != user.displayName) {
      await user.updateDisplayName(profile.username);
    }

    await _profileRef(user.uid).set({
      'id': user.uid,
      'email': user.email,
      ...profile.toUpdateMap(),
    }, SetOptions(merge: true));
  }

  /// Apaga a conta e **tudo** que ela gerou.
  ///
  /// A App Store exige que todo app com cadastro permita excluir a conta de
  /// dentro do proprio app (diretriz 5.1.1(v)) — e nao so desativa-la.
  ///
  /// A ordem importa: os dados saem primeiro, enquanto o usuario ainda esta
  /// autenticado e as regras do Firestore o deixam apagar os proprios
  /// documentos. Se a conta do Auth fosse apagada antes, o que sobrasse no
  /// banco ficaria orfao e inalcancavel.
  ///
  /// [password] e necessaria porque o Firebase so apaga a conta com login
  /// recente; sem reautenticar, uma sessao antiga receberia
  /// `requires-recent-login`.
  Future<void> deleteAccount({required String password}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('Usuário não autenticado');
    }
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const AuthFailure('Esta conta não tem e-mail para confirmar.');
    }

    final uid = user.uid;

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code, e.message);
    }

    try {
      await _deleteUserData(uid);
      await user.delete();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code, e.message);
    } on FirebaseException catch (e) {
      throw AuthFailure('Não foi possível apagar seus dados: ${e.message}');
    }
  }

  /// Remove treinos, exercicios, perfil e imagens do usuario.
  Future<void> _deleteUserData(String uid) async {
    await _deleteQuery(
      _db.collection('workout_history').where('userId', isEqualTo: uid),
    );
    await _deleteQuery(
      _db.collection('user_exercises').where('userId', isEqualTo: uid),
    );
    // Exercicios personalizados que o usuario criou. Os exercicios padrao,
    // compartilhados por todo mundo, ficam.
    await _deleteQuery(
      _db
          .collection('exercises')
          .where('createdBy', isEqualTo: uid)
          .where('isCustom', isEqualTo: true),
    );
    await _profileRef(uid).delete();

    for (final folder in const ['avatars', 'exercises']) {
      await _deleteFolder('$folder/$uid');
    }
  }

  /// Apaga tudo o que a consulta devolver, em lotes.
  ///
  /// Um `WriteBatch` aceita no maximo 500 operacoes, entao a consulta e
  /// consumida de 400 em 400 em vez de tudo de uma vez.
  Future<void> _deleteQuery(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snapshot = await query.limit(400).get();
      if (snapshot.docs.isEmpty) return;

      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (snapshot.docs.length < 400) return;
    }
  }

  /// Apaga as imagens de uma pasta do Storage.
  ///
  /// Uma falha aqui nao impede a exclusao da conta: o usuario pediu para
  /// sair, e travar tudo porque um arquivo resistiu seria pior.
  Future<void> _deleteFolder(String path) async {
    try {
      final listing = await FirebaseStorage.instance.ref(path).listAll();
      await Future.wait(listing.items.map((item) => item.delete()));
    } catch (_) {
      // Pasta inexistente ou sem permissao — segue em frente.
    }
  }

  /// Salva apenas os tempos de descanso (usado pela tela de Perfil).
  Future<void> updateRestTimes(
    String uid, {
    required int betweenSets,
    required int betweenExercises,
  }) {
    return _profileRef(uid).set({
      'restTimeBetweenSets': betweenSets,
      'restTimeBetweenExercises': betweenExercises,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
