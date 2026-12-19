import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import 'achievements.dart';

class AchievementsPage extends ConsumerStatefulWidget {
  const AchievementsPage({super.key});

  @override
  ConsumerState<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends ConsumerState<AchievementsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(achievementSummaryProvider);
    final challenges = ref.watch(challengesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conquistas'),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(
              text:
                  'Conquistas (${summary.unlocked.length}/${summary.items.length})',
            ),
            const Tab(text: 'Desafios'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _AchievementsTab(summary: summary),
          _ChallengesTab(challenges: challenges),
        ],
      ),
    );
  }
}

class _AchievementsTab extends StatelessWidget {
  const _AchievementsTab({required this.summary});

  final AchievementSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final unlocked = summary.unlocked;
    final locked = summary.locked;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        AppCard(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colors.accent.withValues(alpha: 0.9),
              AppColors.secondary.withValues(alpha: 0.85),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.workspace_premium,
                    color: Colors.white,
                    size: 34,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nível ${summary.level}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${Fmt.compactNumber(summary.xp)} XP acumulados',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${unlocked.length}/${summary.items.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: summary.levelProgress,
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${summary.xpInLevel}/${summary.xpForNextLevel} XP para o '
                'nível ${summary.level + 1}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (summary.nextUp != null) ...[
          const SizedBox(height: 14),
          AppCard(
            child: Row(
              children: [
                Icon(
                  summary.nextUp!.achievement.icon,
                  color: summary.nextUp!.achievement.color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Próxima conquista',
                        style: TextStyle(fontSize: 11, color: colors.textMuted),
                      ),
                      Text(
                        summary.nextUp!.achievement.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      AppProgressBar(
                        value: summary.nextUp!.fraction,
                        height: 6,
                        color: summary.nextUp!.achievement.color,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${summary.nextUp!.percent}%',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: summary.nextUp!.achievement.color,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (unlocked.isNotEmpty) ...[
          const SectionHeader(title: 'Desbloqueadas'),
          ...unlocked.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AchievementTile(item: item),
            ),
          ),
          const SizedBox(height: 14),
        ],
        const SectionHeader(title: 'Em andamento'),
        if (locked.isEmpty)
          const EmptyState(
            icon: Icons.celebration,
            message: 'Você desbloqueou tudo. Monstro! 💪',
          )
        else
          ...locked.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AchievementTile(item: item),
            ),
          ),
      ],
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.item});

  final AchievementProgress item;

  String _formatValue(num value) {
    if (item.achievement.kind == AchievementKind.hours) {
      return value.toStringAsFixed(value >= 10 ? 0 : 1);
    }
    if (item.achievement.kind == AchievementKind.volume) {
      return Fmt.compactNumber(value);
    }
    return value.round().toString();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final achievement = item.achievement;
    final unlocked = item.unlocked;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color:
                  unlocked
                      ? achievement.color
                      : achievement.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              unlocked ? achievement.icon : Icons.lock_outline,
              color: unlocked ? Colors.white : achievement.color,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        achievement.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    Text(
                      '+${achievement.xp} XP',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: unlocked ? AppColors.success : colors.textMuted,
                      ),
                    ),
                  ],
                ),
                Text(
                  achievement.description,
                  style: TextStyle(fontSize: 12, color: colors.textMuted),
                ),
                const SizedBox(height: 8),
                AppProgressBar(
                  value: item.fraction,
                  height: 6,
                  color: unlocked ? AppColors.success : achievement.color,
                ),
                const SizedBox(height: 4),
                Text(
                  unlocked
                      ? 'Concluída ✅'
                      : '${_formatValue(item.current)}/'
                          '${_formatValue(achievement.target)}',
                  style: TextStyle(fontSize: 11, color: colors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengesTab extends StatelessWidget {
  const _ChallengesTab({required this.challenges});

  final List<Challenge> challenges;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(
          'Os desafios se renovam sozinhos conforme a semana e o mês viram.',
          style: TextStyle(fontSize: 13, color: colors.textMuted),
        ),
        const SizedBox(height: 16),
        ...challenges.map(
          (challenge) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: challenge.color.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(challenge.icon, color: challenge.color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              challenge.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              challenge.description,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (challenge.completed)
                        const Icon(Icons.check_circle, color: AppColors.success)
                      else
                        AppChip(
                          label: '+${challenge.reward} XP',
                          color: challenge.color,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppProgressBar(
                    value: challenge.fraction,
                    height: 8,
                    color:
                        challenge.completed
                            ? AppColors.success
                            : challenge.color,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        '${challenge.current.toStringAsFixed(0)}'
                        '/${challenge.target.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        challenge.endDate == null
                            ? challenge.timeframe
                            : 'até ${Fmt.date(challenge.endDate!)}',
                        style: TextStyle(fontSize: 11, color: colors.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
