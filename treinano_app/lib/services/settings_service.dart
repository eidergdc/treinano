import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_colors.dart';

/// Preferencias locais do app — equivalente ao `themeStore` do React, que
/// guardava tudo numa chave `treinano-settings` do localStorage.
@immutable
class AppSettings {
  const AppSettings({
    this.isDarkMode = true,
    this.accentColor = AppColors.primary,
    this.fontSize = 'medium',
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.keepScreenOn = false,
    this.notificationsEnabled = true,
  });

  final bool isDarkMode;
  final Color accentColor;

  /// `small` | `medium` | `large`
  final String fontSize;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool keepScreenOn;

  /// Notificacao local quando o descanso termina com o app em segundo plano.
  final bool notificationsEnabled;

  AppSettings copyWith({
    bool? isDarkMode,
    Color? accentColor,
    String? fontSize,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? keepScreenOn,
    bool? notificationsEnabled,
  }) {
    return AppSettings(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      accentColor: accentColor ?? this.accentColor,
      fontSize: fontSize ?? this.fontSize,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.isDarkMode == isDarkMode &&
      other.accentColor == accentColor &&
      other.fontSize == fontSize &&
      other.soundEnabled == soundEnabled &&
      other.vibrationEnabled == vibrationEnabled &&
      other.keepScreenOn == keepScreenOn &&
      other.notificationsEnabled == notificationsEnabled;

  @override
  int get hashCode => Object.hash(
    isDarkMode,
    accentColor,
    fontSize,
    soundEnabled,
    vibrationEnabled,
    keepScreenOn,
    notificationsEnabled,
  );
}

class SettingsService {
  SettingsService(this._prefs);

  final SharedPreferences _prefs;

  static const _kDarkMode = 'treinano.isDarkMode';
  static const _kAccent = 'treinano.accentColor';
  static const _kFontSize = 'treinano.fontSize';
  static const _kSound = 'treinano.soundEnabled';
  static const _kVibration = 'treinano.vibrationEnabled';
  static const _kKeepScreenOn = 'treinano.keepScreenOn';
  static const _kNotifications = 'treinano.notificationsEnabled';

  static Future<SettingsService> create() async =>
      SettingsService(await SharedPreferences.getInstance());

  AppSettings load() {
    return AppSettings(
      isDarkMode: _prefs.getBool(_kDarkMode) ?? true,
      accentColor: Color(
        _prefs.getInt(_kAccent) ?? AppColors.primary.toARGB32(),
      ),
      fontSize: _prefs.getString(_kFontSize) ?? 'medium',
      soundEnabled: _prefs.getBool(_kSound) ?? true,
      vibrationEnabled: _prefs.getBool(_kVibration) ?? true,
      keepScreenOn: _prefs.getBool(_kKeepScreenOn) ?? false,
      notificationsEnabled: _prefs.getBool(_kNotifications) ?? true,
    );
  }

  Future<void> save(AppSettings settings) async {
    await Future.wait([
      _prefs.setBool(_kDarkMode, settings.isDarkMode),
      _prefs.setInt(_kAccent, settings.accentColor.toARGB32()),
      _prefs.setString(_kFontSize, settings.fontSize),
      _prefs.setBool(_kSound, settings.soundEnabled),
      _prefs.setBool(_kVibration, settings.vibrationEnabled),
      _prefs.setBool(_kKeepScreenOn, settings.keepScreenOn),
      _prefs.setBool(_kNotifications, settings.notificationsEnabled),
    ]);
  }

  /// Limpa so as preferencias do app.
  ///
  /// O React chamava `localStorage.clear()` no logout, o que apagava tema,
  /// cor de destaque e tamanho de fonte junto com a sessao. Aqui o logout
  /// nao mexe nas preferencias — isto so e usado pelo botao "Restaurar
  /// padroes" da tela de Configuracoes.
  Future<void> reset() async {
    await Future.wait([
      _prefs.remove(_kDarkMode),
      _prefs.remove(_kAccent),
      _prefs.remove(_kFontSize),
      _prefs.remove(_kSound),
      _prefs.remove(_kVibration),
      _prefs.remove(_kKeepScreenOn),
      _prefs.remove(_kNotifications),
    ]);
  }
}
