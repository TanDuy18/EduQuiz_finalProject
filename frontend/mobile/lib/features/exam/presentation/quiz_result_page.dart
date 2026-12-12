import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/app_back_button.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/history/data/history_repository.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/quiz_grading.dart';
import '../data/quiz_play_repository.dart';
import 'quiz_review_page.dart';

/// Navigation payload passed via GoRouter `extra` to Result & Review screens.
class QuizResultArgs {
  const QuizResultArgs({
    this.initial,
    this.quizId,
    this.quizTitle,
    this.subject,
    this.startedAt,
    this.submittedAt,
    this.durationSeconds,
    this.questionTypes,
  });

  final PlayResult? initial;
  final int? quizId;
  final String? quizTitle;
  final String? subject;
  final DateTime? startedAt;
  final DateTime? submittedAt;
  final int? durationSeconds;
  final Map<int, String>? questionTypes;
}

final attemptResultProvider = FutureProvider.autoDispose.family<PlayResult, int>(
  (ref, attemptId) => ref.watch(quizPlayRepositoryProvider).result(attemptId),
);

final _storedMetaProvider =
    FutureProvider.autoDispose.family<AttemptHistoryEntry?, int>((ref, id) {
      final userId = ref.watch(authControllerProvider).value?.id;
      return ref
          .watch(historyRepositoryProvider)
          .findByAttemptId(userId: userId, attemptId: id);
    });

class QuizResultPage extends ConsumerWidget {
  const QuizResultPage({
    super.key,
    required this.attemptId,
    this.initial,
    this.args,
  });

  final int attemptId;
  final PlayResult? initial;
  final QuizResultArgs? args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final direct = args?.initial ?? initial;
    final storedMeta = ref.watch(_storedMetaProvider(attemptId)).value;

    if (direct != null) {
      return _ResultContent(
        attemptId: attemptId,
        result: direct,
        args: args,
        storedMeta: storedMeta,
      );
    }

    final resultAsync = ref.watch(attemptResultProvider(attemptId));
    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: motionDuration(context, 220),
          child: resultAsync.when(
            loading: () => const Center(
              key: ValueKey('loading'),
              child: CircularProgressIndicator(),
            ),
            error: (err, _) => Center(
              key: const ValueKey('error'),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 44,
                      color: Color(0xFFE11D48),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Không tải được kết quả bài thi',
                      style: AppTheme.heading(size: 17, color: kInk),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Kiểm tra kết nối mạng hoặc thử tải lại.',
                      textAlign: TextAlign.center,
                      style: AppTheme.body(
                        size: 13,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () =>
                          ref.invalidate(attemptResultProvider(attemptId)),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Thử lại'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go('/history'),
                      child: const Text('Về lịch sử làm bài'),
                    ),
                  ],
                ),
              ),
            ),
            data: (fetched) => _ResultContent(
              key: const ValueKey('data'),
              attemptId: attemptId,
              result: fetched,
              args: args,
              storedMeta: storedMeta,
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultContent extends StatelessWidget {
  const _ResultContent({
    super.key,
    required this.attemptId,
    required this.result,
    this.args,
    this.storedMeta,
  });

  final int attemptId;
  final PlayResult result;
  final QuizResultArgs? args;
  final AttemptHistoryEntry? storedMeta;

  @override
  Widget build(BuildContext context) {
    var correctCount = 0;
    var wrongCount = 0;
    var unansweredCount = 0;

    for (final q in result.questions) {
      if (q.selectedOptionIds.isEmpty) {
        unansweredCount++;
      } else if (evaluateQuestionCorrect(q)) {
        correctCount++;
      } else {
        wrongCount++;
      }
    }

    final totalCount = result.questions.isNotEmpty
        ? result.questions.length
        : result.totalCount;
    if (result.questions.isEmpty) {
      correctCount = result.correctCount;
      wrongCount = (totalCount - correctCount).clamp(0, totalCount);
    }

    final answeredCount = (totalCount - unansweredCount).clamp(0, totalCount);
    final accPct = accuracyPercent(correctCount, totalCount);
    final completePct = accuracyPercent(answeredCount, totalCount);
    final performance = evaluateResultPerformance(
      score10: result.score10,
      accuracyPct: accPct,
      wrongCount: wrongCount,
      unansweredCount: unansweredCount,
    );

    final quizId = args?.quizId ?? storedMeta?.quizId;
    final quizTitle =
        args?.quizTitle ?? storedMeta?.title ?? 'Kết quả bài thi #$attemptId';
    final subject = args?.subject ?? storedMeta?.subject;
    final startedAt = args?.startedAt ?? storedMeta?.startedAt;
    final submittedAt = args?.submittedAt ?? storedMeta?.submittedAt;

    Duration? completionDuration;
    if (args?.durationSeconds != null) {
      completionDuration = Duration(seconds: args!.durationSeconds!);
    } else if (storedMeta?.durationSeconds != null) {
      completionDuration = Duration(seconds: storedMeta!.durationSeconds!);
    } else if (startedAt != null &&
        submittedAt != null &&
        submittedAt.isAfter(startedAt)) {
      completionDuration = submittedAt.difference(startedAt);
    }

    final (accentColor, softBg, toneText) = switch (performance.tone) {
      PerformanceTone.success => (
        const Color(0xFF16A34A),
        const Color(0xFFDCFCE7),
        const Color(0xFF166534),
      ),
      PerformanceTone.info => (
        const Color(0xFF0B6FA4),
        const Color(0xFFE0F4FF),
        const Color(0xFF0B6FA4),
      ),
      PerformanceTone.warning => (
        const Color(0xFFD97706),
        const Color(0xFFFEF3C7),
        const Color(0xFF92400E),
      ),
      PerformanceTone.danger => (
        const Color(0xFFE11D48),
        const Color(0xFFFFE4E6),
        const Color(0xFF9F1239),
      ),
    };

    final reviewArgs = QuizReviewArgs(
      result: result,
      quizTitle: quizTitle,
      questionTypes: args?.questionTypes,
    );

    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            // Top bar
            Row(
              children: [
                AppBackButton(
                  fallback: '/history',
                  onTap: () => context.canPop()
                      ? context.pop()
                      : context.go('/history'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Kết quả bài thi',
                    style: AppTheme.heading(
                      size: 18,
                      color: kInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sao chép kết quả',
                  onPressed: () {
                    final summary =
                        'EduQuiz · $quizTitle: ${result.score10.toStringAsFixed(1)}/10 ($correctCount/$totalCount câu đúng · $accPct%)';
                    Clipboard.setData(ClipboardData(text: summary));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã sao chép kết quả bài thi'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.share_rounded, color: kInk),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. HERO SCORE CARD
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
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (subject != null && subject.isNotEmpty)
                          _BadgePill(
                            text: subject,
                            bg: const Color(0xFFE8F0FF),
                            fg: kLink,
                          ),
                        _BadgePill(
                          text: performance.levelLabel,
                          bg: softBg,
                          fg: toneText,
                          icon: Icons.emoji_events_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      quizTitle,
                      textAlign: TextAlign.center,
                      style: AppTheme.heading(
                        size: 20,
                        color: kInk,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      performance.headline,
                      textAlign: TextAlign.center,
                      style: AppTheme.body(
                        size: 13,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Circular Progress + Count-up Score
                    _AnimatedScoreRing(
                      score10: result.score10,
                      accuracyPct: accPct,
                      accentColor: accentColor,
                    ),

                    const SizedBox(height: 22),

                    // 3 Stat Cards: Đúng / Sai / Bỏ qua
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            label: 'Câu đúng',
                            value: '$correctCount',
                            bg: const Color(0xFFDCFCE7),
                            fg: const Color(0xFF166534),
                            icon: Icons.check_circle_rounded,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'Câu sai',
                            value: '$wrongCount',
                            bg: const Color(0xFFFFE4E6),
                            fg: const Color(0xFF9F1239),
                            icon: Icons.cancel_rounded,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'Bỏ qua',
                            value: '$unansweredCount',
                            bg: const Color(0xFFF1F5F9),
                            fg: const Color(0xFF475569),
                            icon: Icons.help_outline_rounded,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. DETAIL METRICS & ANALYSIS CARD
            StaggeredFadeSlide(
              index: 1,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE5EAF2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Phân tích kết quả',
                      style: AppTheme.heading(
                        size: 16,
                        color: kInk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Multi-segment stacked bar
                    _AnimatedBreakdownBar(
                      correctCount: correctCount,
                      wrongCount: wrongCount,
                      unansweredCount: unansweredCount,
                    ),
                    const SizedBox(height: 14),

                    // Completion Progress
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Mức độ hoàn thành',
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.body(
                              size: 12,
                              color: const Color(0xFF475569),
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$answeredCount/$totalCount câu ($completePct%)',
                          style: AppTheme.heading(
                            size: 12,
                            color: kLink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: completePct / 100),
                      duration: motionDuration(context, 550),
                      curve: Curves.easeOutCubic,
                      builder: (_, value, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 7,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation(kLink),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 4 Meta Items in responsive 2-col layout (overflow-safe on 320-360px screens)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final half = (constraints.maxWidth - 10) / 2;
                        final itemWidth = half >= 130 ? half : constraints.maxWidth;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            SizedBox(
                              width: itemWidth,
                              child: _MetaItem(
                                icon: Icons.quiz_outlined,
                                label: 'Tổng câu hỏi',
                                value: '$totalCount câu',
                              ),
                            ),
                            SizedBox(
                              width: itemWidth,
                              child: _MetaItem(
                                icon: Icons.track_changes_rounded,
                                label: 'Tỷ lệ chính xác',
                                value: '$accPct%',
                              ),
                            ),
                            SizedBox(
                              width: itemWidth,
                              child: _MetaItem(
                                icon: Icons.timer_outlined,
                                label: 'Thời gian làm',
                                value: formatDurationVi(completionDuration),
                              ),
                            ),
                            SizedBox(
                              width: itemWidth,
                              child: _MetaItem(
                                icon: Icons.event_available_rounded,
                                label: 'Hoàn thành lúc',
                                value: formatDateTimeVi(submittedAt),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // Feedback banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: softBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        performance.feedback,
                        style: AppTheme.body(
                          size: 13,
                          color: toneText,
                          weight: FontWeight.w500,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 3. ACTION BUTTONS
            StaggeredFadeSlide(
              index: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: () => context.push(
                      '/attempts/$attemptId/review',
                      extra: reviewArgs,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0B6FA4),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.fact_check_rounded),
                    label: const Text('Xem lại đáp án'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            if (quizId != null && quizId > 0) {
                              context.push('/exams/$quizId');
                            } else {
                              context.go('/learn');
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: kInk,
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.replay_rounded, size: 18),
                          label: const Text('Làm lại bài thi'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.go('/home'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: kInk,
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.home_rounded, size: 18),
                          label: const Text('Trang chủ'),
                        ),
                      ),
                    ],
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

class _AnimatedScoreRing extends StatelessWidget {
  const _AnimatedScoreRing({
    required this.score10,
    required this.accuracyPct,
    required this.accentColor,
  });

  final double score10;
  final int accuracyPct;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final targetProgress = (accuracyPct / 100).clamp(0.0, 1.0);
    final duration = motionDuration(context, 750);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final shownScore = (score10 * t).toStringAsFixed(1);
        final shownAcc = (accuracyPct * t).round();
        return SizedBox(
          width: 168,
          height: 168,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 168,
                height: 168,
                child: CircularProgressIndicator(
                  value: targetProgress * t,
                  strokeWidth: 12,
                  strokeCap: StrokeCap.round,
                  backgroundColor: const Color(0xFFE5EAF2),
                  valueColor: AlwaysStoppedAnimation(accentColor),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shownScore,
                    style: AppTheme.heading2(
                      size: 40,
                      color: accentColor,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '/ 10 điểm',
                    style: AppTheme.body(
                      size: 13,
                      color: const Color(0xFF64748B),
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Chính xác $shownAcc%',
                    style: AppTheme.body(
                      size: 11,
                      color: accentColor,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedBreakdownBar extends StatelessWidget {
  const _AnimatedBreakdownBar({
    required this.correctCount,
    required this.wrongCount,
    required this.unansweredCount,
  });

  final int correctCount;
  final int wrongCount;
  final int unansweredCount;

  @override
  Widget build(BuildContext context) {
    final total = (correctCount + wrongCount + unansweredCount).clamp(1, 99999);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motionDuration(context, 600),
      curve: Curves.easeOutCubic,
      builder: (_, t, _) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 12,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth * t;
              final wCorrect = maxW * (correctCount / total);
              final wWrong = maxW * (wrongCount / total);
              final wUnanswered = maxW * (unansweredCount / total);
              return Row(
                children: [
                  if (wCorrect > 0)
                    Container(width: wCorrect, color: const Color(0xFF16A34A)),
                  if (wWrong > 0)
                    Container(width: wWrong, color: const Color(0xFFE11D48)),
                  if (wUnanswered > 0)
                    Container(
                      width: wUnanswered,
                      color: const Color(0xFFCBD5E1),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  final String label;
  final String value;
  final Color bg;
  final Color fg;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTheme.heading2(
              size: 20,
              color: fg,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: AppTheme.body(size: 11, color: fg, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: const Color(0xFF0B6FA4)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body(size: 11, color: const Color(0xFF64748B)),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.heading(
                    size: 13,
                    color: kInk,
                    fontWeight: FontWeight.w700,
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

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.text,
    required this.bg,
    required this.fg,
    this.icon,
  });

  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: AppTheme.heading(
              size: 11,
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
