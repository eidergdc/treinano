import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../providers/app_providers.dart';
import '../../services/feedback_service.dart';
import '../../services/notification_service.dart';

/// Preferencias do app. Porta o `Settings.jsx`, mas aplicando cada mudanca
/// na hora em vez de exigir um botao "Salvar" (e por consequencia some a
/// verificacao manual de localStorage que o React fazia depois de gravar).
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardTitle(
                  icon: Icons.palette_outlined,
                  title: 'Aparência',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.isDarkMode,
                  onChanged:
                      (value) => controller.update(
                        settings.copyWith(isDarkMode: value),
                      ),
                  secondary: Icon(
                    settings.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                  ),
                  title: const Text('Tema escuro'),
                  subtitle: Text(
                    settings.isDarkMode ? 'Ativado' : 'Desativado',
                    style: TextStyle(color: colors.textMuted, fontSize: 12),
                  ),
                ),
                const Divider(height: 24),
                Text(
                  'Cor de destaque',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final accent in AppColors.accents)
                      _ColorSwatch(
                        color: accent.color,
                        name: accent.name,
                        selected:
                            settings.accentColor.toARGB32() ==
                            accent.color.toARGB32(),
                        onTap:
                            () => controller.update(
                              settings.copyWith(accentColor: accent.color),
                            ),
                      ),
                  ],
                ),
                const Divider(height: 28),
                Text(
                  'Tamanho da fonte',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'small', label: Text('Pequeno')),
                    ButtonSegment(value: 'medium', label: Text('Médio')),
                    ButtonSegment(value: 'large', label: Text('Grande')),
                  ],
                  selected: {settings.fontSize},
                  onSelectionChanged:
                      (value) => controller.update(
                        settings.copyWith(fontSize: value.first),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardTitle(
                  icon: Icons.notifications_outlined,
                  title: 'Durante o treino',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.soundEnabled,
                  onChanged:
                      (value) => controller.update(
                        settings.copyWith(soundEnabled: value),
                      ),
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Sons de alerta'),
                  subtitle: Text(
                    'Avisos nos últimos segundos do descanso',
                    style: TextStyle(color: colors.textMuted, fontSize: 12),
                  ),
                ),
                if (settings.soundEnabled)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        await FeedbackService.instance.initialize();
                        await FeedbackService.instance.alert(AlertLevel.urgent);
                      },
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Testar som'),
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.vibrationEnabled,
                  onChanged: (value) {
                    controller.update(
                      settings.copyWith(vibrationEnabled: value),
                    );
                    if (value) FeedbackService.instance.success();
                  },
                  secondary: const Icon(Icons.vibration),
                  title: const Text('Vibração'),
                  subtitle: Text(
                    'Resposta tátil ao marcar séries e no fim do descanso',
                    style: TextStyle(color: colors.textMuted, fontSize: 12),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.notificationsEnabled,
                  onChanged: (value) async {
                    if (value) {
                      final granted =
                          await NotificationService.instance
                              .requestPermission();
                      if (!granted && context.mounted) {
                        AppMessenger.info(
                          context,
                          'Autorize as notificações nos ajustes do sistema '
                          'para receber o aviso de fim de descanso.',
                        );
                      }
                    } else {
                      await NotificationService.instance.cancelAll();
                    }
                    await controller.update(
                      settings.copyWith(notificationsEnabled: value),
                    );
                  },
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Avisar com o app fechado'),
                  subtitle: Text(
                    'Notificação quando o descanso termina, mesmo fora do app',
                    style: TextStyle(color: colors.textMuted, fontSize: 12),
                  ),
                ),
                if (settings.notificationsEnabled)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        final ok =
                            await NotificationService.instance
                                .sendTestNotification();
                        if (!context.mounted) return;
                        if (ok) {
                          AppMessenger.info(
                            context,
                            'Feche o app agora — a notificação chega em 5s.',
                          );
                        } else {
                          AppMessenger.error(
                            context,
                            'Permissão negada. Autorize em Ajustes > Treinano '
                            '> Notificações.',
                          );
                        }
                      },
                      icon: const Icon(Icons.send, size: 18),
                      label: const Text('Testar notificação'),
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.keepScreenOn,
                  onChanged:
                      (value) => controller.update(
                        settings.copyWith(keepScreenOn: value),
                      ),
                  secondary: const Icon(Icons.screen_lock_portrait),
                  title: const Text('Manter a tela ligada'),
                  subtitle: Text(
                    'Evita que o celular apague durante o treino',
                    style: TextStyle(color: colors.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardTitle(icon: Icons.info_outline, title: 'Sobre'),
                _AboutRow(label: 'Versão', value: '1.0.0'),
                _AboutRow(label: 'Projeto Firebase', value: 'treinano'),
                const SizedBox(height: 14),
                Text(
                  'Seus treinos ficam salvos na nuvem e aparecem em qualquer '
                  'aparelho onde você entrar com a mesma conta.',
                  style: TextStyle(fontSize: 12.5, color: colors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () async {
              final confirmed = await confirmDialog(
                context,
                title: 'Restaurar padrões',
                message:
                    'Isso volta tema, cor, fonte, som e vibração ao padrão. '
                    'Seus treinos não são afetados.',
                confirmLabel: 'Restaurar',
              );
              if (!confirmed) return;
              await controller.reset();
              if (context.mounted) {
                AppMessenger.info(context, 'Configurações restauradas');
              }
            },
            icon: const Icon(Icons.restart_alt),
            label: const Text('Restaurar padrões'),
          ),
        ],
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.accent),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? colors.text : Colors.transparent,
                width: 3,
              ),
              boxShadow:
                  selected
                      ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.5),
                          blurRadius: 12,
                        ),
                      ]
                      : null,
            ),
            child:
                selected
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : null,
          ),
          const SizedBox(height: 4),
          Text(name, style: TextStyle(fontSize: 10, color: colors.textMuted)),
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: colors.textMuted),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
