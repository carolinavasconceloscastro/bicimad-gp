import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/motion.dart';
import '../../achievements/domain/achievement.dart';
import '../domain/next_goal.dart';
import '../domain/weekly_streak.dart';

/// Fila de Mi Perfil con los dos motivos para volver: la racha semanal (un
/// hábito que no quieres romper) y el siguiente objetivo (una meta cercana
/// y concreta).
class EngagementRow extends StatelessWidget {
  const EngagementRow({
    required this.streak,
    required this.goal,
    this.onGoalTap,
    super.key,
  });

  final WeeklyStreak? streak;
  final AchievementProgress? goal;
  final VoidCallback? onGoalTap;

  @override
  Widget build(BuildContext context) {
    final streakCard = streak == null ? null : StreakCard(streak: streak!);
    final goalCard = goal == null
        ? null
        : NextGoalCard(progress: goal!, onTap: onGoalTap);
    if (streakCard == null && goalCard == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?goalCard,
        if (streakCard != null && goalCard != null) const SizedBox(height: 10),
        ?streakCard,
      ],
    );
  }
}

class StreakCard extends StatelessWidget {
  const StreakCard({required this.streak, super.key});

  final WeeklyStreak streak;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final lit = streak.current > 0;
    final flameColor = streak.atRisk
        ? AppPalette.textMuted
        : lit
        ? const Color(0xFFFF8A3D)
        : AppPalette.outlineStrong;
    final (caption, captionColor) = streak.current == 0
        ? ('Haz un viaje esta semana para empezar', AppPalette.textMuted)
        : streak.atRisk
        ? ('Pedalea antes del domingo para no perderla', bicimadArcadeYellow)
        : (
            streak.best > streak.current
                ? 'Tu mejor racha: ${streak.best}'
                : '¡Es tu mejor racha!',
            AppPalette.textMuted,
          );
    return Card(
      key: const ValueKey('weekly-streak-card'),
      child: Semantics(
        label:
            'Racha semanal: ${streak.current} '
            '${streak.current == 1 ? 'semana' : 'semanas'}. $caption',
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Racha semanal',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppPalette.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _Flame(color: flameColor, pulse: lit && !streak.atRisk),
                      const SizedBox(width: 6),
                      CountUpText(
                        value: streak.current.toDouble(),
                        format: (v) => v.round().toString(),
                        duration: const Duration(milliseconds: 800),
                        style: textTheme.headlineMedium?.copyWith(height: 1),
                      ),
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          streak.current == 1 ? 'semana' : 'semanas',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppPalette.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: captionColor,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Llama que crece una vez al aparecer (finita; sin bucle).
class _Flame extends StatelessWidget {
  const _Flame({required this.color, required this.pulse});

  final Color color;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.local_fire_department_rounded,
      color: color,
      size: 30,
    );
    if (!pulse || reduceMotionOf(context)) return icon;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      builder: (context, t, child) {
        final scale = 0.6 + 0.4 * Curves.elasticOut.transform(t);
        return Transform.scale(
          scale: scale,
          alignment: Alignment.bottomCenter,
          child: child,
        );
      },
      child: icon,
    );
  }
}

class NextGoalCard extends StatelessWidget {
  const NextGoalCard({required this.progress, this.onTap, super.key});

  final AchievementProgress progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final next = progress.nextLevel!;
    final remaining = progress.remainingForNext;
    final fraction = nextGoalFraction(progress);
    final unit = remaining == 1
        ? progress.definition.requirementUnitSingular
        : progress.definition.requirementUnit;
    final message =
        'Te ${remaining == 1 ? 'falta' : 'faltan'} $remaining $unit '
        'para ${next.id.displayName}';
    return Card(
      key: const ValueKey('next-goal-card'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: onTap != null,
          label: 'Próximo objetivo, ${progress.definition.name}. $message',
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 54,
                    child: Opacity(
                      opacity: progress.currentLevel == null ? 0.55 : 1,
                      child: SvgPicture.asset(
                        next.assetPath,
                        width: 54,
                        height: 54,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Próximo objetivo',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppPalette.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          progress.definition.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _GoalBar(fraction: fraction),
                        const SizedBox(height: 6),
                        Text(
                          message,
                          key: const ValueKey('next-goal-message'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final target = math.max(0.04, fraction);
    Widget bar(double value) => ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ColoredBox(color: AppPalette.surfaceHighest),
            ),
            FractionallySizedBox(
              widthFactor: value,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppPalette.primary, bicimadArcadeYellow],
                  ),
                ),
                child: SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
    if (reduceMotionOf(context)) return bar(target);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 1100),
      curve: appEntranceCurve,
      builder: (context, value, _) => bar(value),
    );
  }
}
