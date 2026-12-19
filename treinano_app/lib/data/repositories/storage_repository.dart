import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Upload de imagens para o Firebase Storage, no mesmo bucket e no mesmo
/// layout de pastas do app React (`images/{uid}/{arquivo}`).
class StorageRepository {
  StorageRepository({FirebaseStorage? storage, ImagePicker? picker})
    : _storage = storage ?? FirebaseStorage.instance,
      _picker = picker ?? ImagePicker();

  final FirebaseStorage _storage;
  final ImagePicker _picker;

  /// Abre a galeria ou a camera e devolve o arquivo escolhido.
  Future<File?> pickImage({required ImageSource source}) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 92,
    );
    if (picked == null) return null;
    return File(picked.path);
  }

  /// Comprime para no maximo ~1 MB / 1200px, igual ao
  /// `browser-image-compression` do app web.
  Future<File> _compress(File file) async {
    final dir = await getTemporaryDirectory();
    final target =
        '${dir.path}/treinano_${DateTime.now().microsecondsSinceEpoch}.jpg';

    final result = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      target,
      minWidth: 1200,
      minHeight: 1200,
      quality: 80,
      format: CompressFormat.jpeg,
    );

    return result == null ? file : File(result.path);
  }

  /// Envia a imagem e devolve a URL publica de download.
  Future<String> uploadImage({
    required String uid,
    required File file,
    String folder = 'images',
  }) async {
    final compressed = await _compress(file);
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final ref = _storage.ref().child('$folder/$uid/$name');

    await ref.putFile(compressed, SettableMetadata(contentType: 'image/jpeg'));
    return ref.getDownloadURL();
  }

  /// Remove um arquivo a partir da URL de download. Erros sao ignorados:
  /// uma imagem orfa no Storage nao pode impedir o usuario de salvar.
  Future<void> deleteByUrl(String url) async {
    if (url.isEmpty) return;
    try {
      await _storage.refFromURL(url).delete();
    } catch (_) {
      // Arquivo ja removido ou URL externa — nada a fazer.
    }
  }
}

/// Converte links do YouTube para a forma `embed`, igual ao
/// `convertYouTubeUrl` do ImageUpload.jsx.
String normalizeVideoUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return '';

  final patterns = <RegExp>[
    RegExp(r'(?:https?://)?(?:www\.)?youtube\.com/watch\?v=([^&]+)'),
    RegExp(r'(?:https?://)?(?:www\.)?youtu\.be/([^?]+)'),
    RegExp(r'(?:https?://)?(?:www\.)?youtube\.com/embed/([^?]+)'),
    RegExp(r'(?:https?://)?(?:www\.)?youtube\.com/shorts/([^?]+)'),
  ];

  for (final pattern in patterns) {
    final match = pattern.firstMatch(trimmed);
    if (match != null && match.groupCount >= 1) {
      return 'https://www.youtube.com/embed/${match.group(1)}';
    }
  }
  return trimmed;
}
