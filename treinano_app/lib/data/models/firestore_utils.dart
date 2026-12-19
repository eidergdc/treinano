import 'package:cloud_firestore/cloud_firestore.dart';

/// Leitura tolerante de documentos do Firestore.
///
/// O app React gravava os mesmos campos ora em `snake_case`
/// (`current_weight`, `progress_level`...), ora em `camelCase`
/// (`currentWeight`, `progressLevel`...), dependendo de qual funcao escreveu
/// o documento. Era a causa do bug em que um exercicio recem-criado perdia o
/// peso inicial no primeiro treino concluido.
///
/// Aqui a leitura aceita as duas grafias e a escrita e sempre canonica
/// (camelCase), entao os documentos antigos vao se normalizando conforme sao
/// usados — sem migracao e sem perder nada.
class Fs {
  const Fs._();

  /// Primeiro valor nao-nulo entre as chaves informadas.
  static Object? pick(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null) return value;
    }
    return null;
  }

  static String? str(Map<String, dynamic> data, List<String> keys) {
    final value = pick(data, keys);
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static double? number(Map<String, dynamic> data, List<String> keys) =>
      toDouble(pick(data, keys));

  static int? integer(Map<String, dynamic> data, List<String> keys) =>
      toInt(pick(data, keys));

  static bool? boolean(Map<String, dynamic> data, List<String> keys) {
    final value = pick(data, keys);
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.toLowerCase() == 'true';
    return null;
  }

  static DateTime? date(Map<String, dynamic> data, List<String> keys) =>
      toDate(pick(data, keys));

  static double? toDouble(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.replaceAll(',', '.'));
    return null;
  }

  static int? toInt(Object? value) {
    if (value == null) return null;
    if (value is num) return value.round();
    if (value is String) {
      return int.tryParse(value) ?? double.tryParse(value)?.round();
    }
    return null;
  }

  /// Datas vem como `Timestamp` (gravado pelo SDK nativo), como `String` ISO
  /// (gravado pelo `new Date().toISOString()` do React) ou como milissegundos.
  static DateTime? toDate(Object? value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    if (value is String) return DateTime.tryParse(value);
    if (value is Map) {
      // Formato serializado `{seconds, nanoseconds}` do SDK web.
      final seconds = toInt(value['seconds'] ?? value['_seconds']);
      if (seconds != null) {
        return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
      }
    }
    return null;
  }

  static Map<String, dynamic>? map(
    Map<String, dynamic> data,
    List<String> keys,
  ) {
    final value = pick(data, keys);
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  static List<Map<String, dynamic>> mapList(
    Map<String, dynamic> data,
    List<String> keys,
  ) {
    final value = pick(data, keys);
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static List<String> stringList(Map<String, dynamic> data, List<String> keys) {
    final value = pick(data, keys);
    if (value is! List) return const [];
    return value.map((e) => e.toString()).toList();
  }
}
