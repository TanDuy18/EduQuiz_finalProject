import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';

import '../domain/fishing_models.dart';

/// Summary screen shown when the Fishing Mini-Game ends (all questions done or 0 lives).
/// Synchronized with EduQuiz's light card design system.
class GameResultScreen extends StatelessWidget {
  const GameResultScreen({
    super.key,
    required this.result,
    required this.quizTitle,
    required this.onReplay,
    required this.onReview,
    required this.onHome,
  });

  final FishingGameResult result;
  final String quizTitle;
  final VoidCallback onReplay;
  final VoidCallback onReview;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final wonAll = result.livesLost < result.maxLives;
    final accPct = result.accuracyPct;
    final accentColor = accPct >= 80
        ? const Color(0xFF16A34A)
        : accPct >= 50
        ? const Color(0xFF0B6FA4)
        : const Color(0xFFE11D48);

    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: [
            StaggeredFadeSlide(
              index: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE5EAF2)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: wonAll
                            ? const Color(0xFFE0F4FF)
                            : const Color(0xFFFFE4E6),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            wonAll
                                ? Icons.emoji_events_rounded
                                : Icons.favorite_border_rounded,
                            size: 15,
                            color: wonAll
                                ? const Color(0xFF0B6FA4)
                                : const Color(0xFF9F1239),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            wonAll
                                ? 'Hoàn thành săn cá!'
                                : 'Hết mạng · Thử lại nhé!',
                            style: AppTheme.heading(
                              size: 12,
                              color: wonAll
                                  ? const Color(0xFF0B6FA4)
                                  : const Color(0xFF9F1239),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      quizTitle,
                      textAlign: TextAlign.center,
                      style: AppTheme.heading(
                        size: 19,
                        color: kInk,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Animated Count-up Score + Accuracy Ring
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: motionDuration(context, 700),
                      curve: Curves.easeOutCubic,
                      builder: (_, t, _) => SizedBox(
                        width: 162,
                        height: 162,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 162,
                              height: 162,
                              child: CircularProgressIndicator(
                                value: (accPct / 100) * t,
                                strokeWidth: 11,
                                strokeCap: StrokeCap.round,
                                backgroundColor: const Color(0xFFE5EAF2),
                                valueColor: AlwaysStoppedAnimation(accentColor),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(result.totalScore * t).round()}',
                                  style: AppTheme.heading2(
                                    size: 36,
                                    color: accentColor,
                                    fontWeight: FontWeight.w800,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tổng điểm',
                                  style: AppTheme.body(
                                    size: 12,
                                    color: const Color(0xFF64748B),
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Chính xác ${(accPct * t).round()}%',
                                  style: AppTheme.heading(
                                    size: 11,
                                    color: accentColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 3 Main Answer Breakdown Cards
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryBox(
                            label: 'Đúng',
                            value: '${result.correctCount}',
                            bg: const Color(0xFFDCFCE7),
                            fg: const Color(0xFF166534),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryBox(
                            label: 'Sai',
                            value: '${result.wrongCount}',
                            bg: const Color(0xFFFFE4E6),
                            fg: const Color(0xFF9F1239),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryBox(
                            label: 'Hết giờ',
                            value: '${result.timeoutCount}',
                            bg: const Color(0xFFF1F5F9),
                            fg: const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Secondary Metrics (Max Combo, Lives Lost, Accuracy)
                    Row(
                      children: [
                        Expanded(
                          child: _MiniMetric(
                            icon: Icons.local_fire_department_rounded,
                            color: const Color(0xFFF59E0B),
                            label: 'Combo cao nhất',
                            value: 'x${result.maxCombo}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MiniMetric(
                            icon: Icons.favorite_rounded,
                            color: const Color(0xFFE11D48),
                            label: 'Mạng đã mất',
                            value: '${result.livesLost}/${result.maxLives}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Action Buttons
            StaggeredFadeSlide(
              index: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: onReplay,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0B6FA4),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('Chơi lại'),
                  ),
                  const SizedBox(height: 10),
                  if (result.records.isNotEmpty) ...[
                    OutlinedButton.icon(
                      onPressed: onReview,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: const Color(0xFF0B6FA4),
                        side: const BorderSide(color: Color(0xFF0B6FA4)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.fact_check_outlined, size: 18),
                      label: const Text('Xem lại câu trả lời'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton.icon(
                    onPressed: onHome,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: kInk,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.home_rounded, size: 18),
                    label: const Text('Quay về trang chủ'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    required this.label,
    required this.value,
    required this.bg,
    required this.fg,
  });

  final String label;
  final String value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTheme.heading2(
              size: 20,
              color: fg,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.body(size: 11, color: fg, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body(
                    size: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
                Text(
                  value,
                  style: AppTheme.heading2(
                    size: 14,
                    color: kInk,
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
