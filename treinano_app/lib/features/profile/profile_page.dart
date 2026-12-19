import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';
import '../../providers/app_providers.dart';
import '../stats/workout_stats.dart';
import 'delete_account_sheet.dart';
import 'personal_info_sheet.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final profileAsync = ref.watch(profileProvider);
    final profile = profileAsync.value;
    final history = ref.watch(workoutHistoryProvider).value ?? const [];
    final user = ref.watch(currentUserProvider);

    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            tooltip: 'Conquistas',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () => context.push('/achievements'),
          ),
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _ProfileHeader(profile: profile, email: user?.email ?? ''),
          const SizedBox(height: 16),
          _PersonalInfoCard(profile: profile),
          const SizedBox(height: 16),
          _RestTimesCard(profile: profile),
          const SizedBox(height: 16),
          _StatsCard(history: history),
          const SizedBox(height: 16),
          _HistoryCard(history: history),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
            ),
            onPressed: () async {
              final confirmed = await confirmDialog(
                context,
                title: 'Sair da conta',
                message: 'Você precisará entrar de novo para ver seus treinos.',
                confirmLabel: 'Sair',
                destructive: true,
              );
              if (!confirmed) return;
              await ref.read(authRepositoryProvider).signOut();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sair da conta'),
          ),
          const SizedBox(height: 10),
          // Exigencia da App Store: quem cria conta no app tem de poder
          // apaga-la no app (diretriz 5.1.1(v)).
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: colors.textMuted),
            onPressed: () async {
              final apagou = await showDeleteAccountSheet(context);
              if (!apagou || !context.mounted) return;
              AppMessenger.show(
                context,
                'Sua conta foi excluída.',
                icon: Icons.check_circle,
              );
            },
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Excluir minha conta'),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Treinano · versão 1.0.0',
              style: TextStyle(fontSize: 12, color: colors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends ConsumerStatefulWidget {
  const _ProfileHeader({required this.profile, required this.email});

  final UserProfile profile;
  final String email;

  @override
  ConsumerState<_ProfileHeader> createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends ConsumerState<_ProfileHeader> {
  bool _uploading = false;

  Future<void> _editName() async {
    final controller = TextEditingController(text: widget.profile.username);
    final name = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Seu nome'),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.of(context).pop(controller.text.trim()),
                child: const Text('Salvar'),
              ),
            ],
          ),
    );
    controller.dispose();

    if (name == null || name.isEmpty || !mounted) return;

    try {
      await ref
          .read(authRepositoryProvider)
          .updateProfile(widget.profile.copyWith(username: name));
      if (mounted) AppMessenger.success(context, 'Perfil atualizado');
    } catch (_) {
      if (mounted) AppMessenger.error(context, 'Não foi possível salvar.');
    }
  }

  Future<void> _changeAvatar() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Escolher da galeria'),
                  onTap: () => Navigator.of(context).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Tirar foto'),
                  onTap: () => Navigator.of(context).pop(ImageSource.camera),
                ),
                if (widget.profile.avatarUrl.isNotEmpty)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: AppColors.danger,
                    ),
                    title: const Text(
                      'Remover foto',
                      style: TextStyle(color: AppColors.danger),
                    ),
                    onTap: () => Navigator.of(context).pop(null),
                  ),
              ],
            ),
          ),
    );

    final storage = ref.read(storageRepositoryProvider);
    final uid = ref.read(currentUserIdProvider);
    if (uid == null || !mounted) return;

    if (source == null) {
      // Pode ser "remover foto" ou um toque fora da folha; so remove
      // quando ja existe uma foto.
      if (widget.profile.avatarUrl.isEmpty) return;
      await ref
          .read(authRepositoryProvider)
          .updateProfile(widget.profile.copyWith(avatarUrl: ''));
      return;
    }

    File? file;
    try {
      file = await storage.pickImage(source: source);
    } catch (_) {
      if (mounted) {
        AppMessenger.error(context, 'Não foi possível acessar as imagens.');
      }
      return;
    }
    if (file == null) return;

    setState(() => _uploading = true);
    try {
      final url = await storage.uploadImage(
        uid: uid,
        file: file,
        folder: 'avatars',
      );
      await ref
          .read(authRepositoryProvider)
          .updateProfile(widget.profile.copyWith(avatarUrl: url));
      if (mounted) AppMessenger.success(context, 'Foto atualizada');
    } catch (_) {
      if (mounted) AppMessenger.error(context, 'Falha ao enviar a foto.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AppCard(
      child: Row(
        children: [
          Stack(
            children: [
              UserAvatar(
                imageUrl: widget.profile.avatarUrl,
                name: widget.profile.username,
                size: 72,
              ),
              if (_uploading)
                const Positioned.fill(
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Material(
                  color: colors.accent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _uploading ? null : _changeAvatar,
                    child: const Padding(
                      padding: EdgeInsets.all(5),
                      child: Icon(
                        Icons.photo_camera,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.profile.username.isEmpty
                      ? 'Sem nome'
                      : widget.profile.username,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.email,
                  style: TextStyle(fontSize: 13, color: colors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: _editName,
          ),
        ],
      ),
    );
  }
}

class _PersonalInfoCard extends ConsumerWidget {
  const _PersonalInfoCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    final rows = <({String label, String value})>[
      if (profile.age != null) (label: 'Idade', value: '${profile.age} anos'),
      if (profile.height != null)
        (label: 'Altura', value: '${Fmt.weight(profile.height!)} cm'),
      if (profile.weight != null)
        (label: 'Peso atual', value: '${Fmt.weight(profile.weight!)} kg'),
      if (profile.targetWeight != null)
        (
          label: 'Meta de peso',
          value: '${Fmt.weight(profile.targetWeight!)} kg',
        ),
      if (profile.goal != null)
        (
          label: 'Objetivo',
          value: ProfileOptions.goals[profile.goal] ?? profile.goal!,
        ),
      if (profile.experienceLevel != null)
        (
          label: 'Experiência',
          value:
              ProfileOptions.experienceLevels[profile.experienceLevel] ??
              profile.experienceLevel!,
        ),
      if (profile.trainingTime != null)
        (
          label: 'Tempo treinando',
          value:
              ProfileOptions.trainingTimes[profile.trainingTime] ??
              profile.trainingTime!,
        ),
      (label: 'Meta semanal', value: '${profile.weeklyGoal} treinos'),
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Informações pessoais',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () async {
                  final updated = await showPersonalInfoSheet(
                    context,
                    profile: profile,
                  );
                  if (updated == null || !context.mounted) return;
                  try {
                    await ref
                        .read(authRepositoryProvider)
                        .updateProfile(updated);
                    if (context.mounted) {
                      AppMessenger.success(context, 'Informações salvas');
                    }
                  } catch (_) {
                    if (context.mounted) {
                      AppMessenger.error(context, 'Não foi possível salvar.');
                    }
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (rows.length <= 1)
            Text(
              'Preencha seus dados para receber sugestões mais afinadas com '
              'o seu objetivo.',
              style: TextStyle(fontSize: 13, color: colors.textMuted),
            )
          else
            ...rows.map(
              (row) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.label,
                        style: TextStyle(fontSize: 13, color: colors.textMuted),
                      ),
                    ),
                    Text(
                      row.value,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (profile.bio != null && profile.bio!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              profile.bio!,
              style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: colors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RestTimesCard extends ConsumerWidget {
  const _RestTimesCard({required this.profile});

  final UserProfile profile;

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    var betweenSets = profile.restTimeBetweenSets;
    var betweenExercises = profile.restTimeBetweenExercises;

    final saved = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: const Text('Tempos de descanso'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Entre séries do mesmo exercício',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        initialValue:
                            ProfileOptions.restBetweenSets.containsKey(
                                  betweenSets,
                                )
                                ? betweenSets
                                : 45,
                        isDense: true,
                        items: [
                          for (final entry
                              in ProfileOptions.restBetweenSets.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                        ],
                        onChanged:
                            (value) =>
                                setState(() => betweenSets = value ?? 45),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Entre exercícios diferentes',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        initialValue:
                            ProfileOptions.restBetweenExercises.containsKey(
                                  betweenExercises,
                                )
                                ? betweenExercises
                                : 90,
                        isDense: true,
                        items: [
                          for (final entry
                              in ProfileOptions.restBetweenExercises.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                        ],
                        onChanged:
                            (value) =>
                                setState(() => betweenExercises = value ?? 90),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Salvar'),
                    ),
                  ],
                ),
          ),
    );

    if (saved != true || !context.mounted) return;

    try {
      await ref
          .read(authRepositoryProvider)
          .updateRestTimes(
            profile.id,
            betweenSets: betweenSets,
            betweenExercises: betweenExercises,
          );
      if (context.mounted) {
        AppMessenger.success(context, 'Tempos de descanso atualizados');
      }
    } catch (_) {
      if (context.mounted) {
        AppMessenger.error(context, 'Não foi possível salvar.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Descanso',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => _edit(context, ref),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Entre séries',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                    Text(
                      Fmt.restTime(profile.restTimeBetweenSets),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Entre exercícios',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                    Text(
                      Fmt.restTime(profile.restTimeBetweenExercises),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.history});

  final List<WorkoutSession> history;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (history.isEmpty) {
      return const EmptyState(
        icon: Icons.bar_chart,
        message: 'Nenhuma estatística ainda. Faça seu primeiro treino!',
      );
    }

    final sorted = [...history]
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final daysSince = WorkoutStats.daysSinceLastWorkout(history);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Estatísticas',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.4,
            children: [
              StatTile(
                icon: Icons.event_available,
                label: 'Total de treinos',
                value: '${history.length}',
                color: AppColors.primary,
              ),
              StatTile(
                icon: Icons.schedule,
                label: 'Tempo total',
                value: Fmt.duration(WorkoutStats.totalSeconds(history)),
                color: AppColors.orange,
              ),
              StatTile(
                icon: Icons.timer,
                label: 'Treino mais longo',
                value: Fmt.duration(
                  WorkoutStats.longestWorkoutSeconds(history),
                ),
                color: AppColors.secondary,
              ),
              StatTile(
                icon: Icons.av_timer,
                label: 'Tempo médio',
                value: Fmt.duration(WorkoutStats.averageSeconds(history)),
                color: AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                _InfoRow(
                  label: 'Primeiro treino',
                  value: Fmt.date(sorted.first.startTime),
                ),
                _InfoRow(
                  label: 'Último treino',
                  value: Fmt.date(sorted.last.startTime),
                ),
                _InfoRow(
                  label: 'Grupo do último treino',
                  value:
                      sorted.last.category.isEmpty
                          ? 'Outro'
                          : sorted.last.category,
                ),
                _InfoRow(
                  label: 'Dias sem treinar',
                  value: daysSince <= 0 ? 'Treinou hoje' : '$daysSince',
                ),
              ],
            ),
          ),
          if (daysSince > 3) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Faz $daysSince dias desde o último treino. Bora voltar?',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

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

class _HistoryCard extends StatefulWidget {
  const _HistoryCard({required this.history});

  final List<WorkoutSession> history;

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  int _visible = 10;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (widget.history.isEmpty) return const SizedBox.shrink();

    final shown = widget.history.take(_visible).toList();
    final remaining = widget.history.length - shown.length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Histórico de treinos',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 14),
          for (final session in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.calendar_today,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                      if (session != shown.last)
                        Container(width: 2, height: 30, color: colors.border),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.category.isEmpty
                              ? Fmt.date(session.startTime)
                              : '${Fmt.date(session.startTime)} · '
                                  '${session.category}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          '${Fmt.time(session.startTime)} · '
                          '${Fmt.timer(session.duration)} · '
                          '${session.exerciseCount} exercícios · '
                          '${session.completedSetCount} séries',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (remaining > 0)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _visible += 20),
                child: Text('Ver mais $remaining treinos'),
              ),
            ),
        ],
      ),
    );
  }
}
