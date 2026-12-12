import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:flutter/material.dart';

/// Top HUD bar for the Fishing Mini-Game:
/// Exit button, animated 3-heart lives, count-up score, combo badge, and countdown timer.
class GameStatusBar extends StatelessWidget {
  const GameStatusBar({
    super.key,
    required this.score,
    required this.lives,
    required this.maxLives,
    required this.combo,
    required this.secondsLeft,
    required this.onExit,
  });

  final int score;
  final int lives;
  final int maxLives;
  final int combo;
  final int secondsLeft;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final lowTime = secondsLeft <= 5;
    final dur = motionDuration(context, 220);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          // Exit button
          Material(
            color: Colors.white.withValues(alpha: 0.2),
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: 'Thoát trò chơi',
              onPressed: onExit,
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
            ),
          ),
          const SizedBox(width: 8),

          // Lives (Hearts)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < maxLives; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  AnimatedScale(
                    scale: i < lives ? 1.0 : 0.72,
                    duration: dur,
                    curve: Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: i < lives ? 1.0 : 0.35,
                      duration: dur,
                      child: Icon(
                        i < lives
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                        color: i < lives
                            ? const Color(0xFFFF5E7E)
                            : Colors.white70,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Score & Combo
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        size: 16,
                        color: Color(0xFFFDE047),
                      ),
                      const SizedBox(width: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: score.toDouble()),
                        duration: motionDuration(context, 300),
                        curve: Curves.easeOutCubic,
                        builder: (_, val, _) => Text(
                          '${val.round()}',
                          style: AppTheme.heading2(
                            size: 14,
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: dur,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: CurvedAnimation(
                      parent: anim,
                      curve: Curves.easeOutBack,
                    ),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: combo >= 2
                      ? Container(
                          key: ValueKey('combo_$combo'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'x$combo',
                            style: AppTheme.heading2(
                              size: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('no_combo')),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Countdown Timer
          AnimatedContainer(
            duration: dur,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: lowTime
                  ? const Color(0xFFE11D48)
                  : Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: lowTime
                    ? const Color(0xFFFECDD3)
                    : Colors.white.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.timer_outlined,
                  size: 15,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  '${secondsLeft}s',
                  style: AppTheme.heading2(
                    size: 13,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
