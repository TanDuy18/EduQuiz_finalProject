import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/exam/data/quiz_grading.dart';
import 'package:eduquiz/features/exam/presentation/quiz_result_page.dart';
import 'package:eduquiz/features/exam/widgets/exam_card.dart';
import 'package:eduquiz/features/home/widgets/bottom_nav.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/history_repository.dart';

enum _HistoryFilter { all, inProgress, completed }

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  _HistoryFilter _filter = _HistoryFilter.all;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.value;
    final historyAsync = ref.watch(attemptHistoryProvider);

    return Scaffold(
      backgroundColor: kPageBg,
      bottomNavigationBar: AppBottomNav(
        currentIndex: 3,
        avatarUrl: user?.avatarUrl,
        onTap: (i) {
          if (i != 3) AppBottomNav.goTo(context, i);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(attemptHistoryProvider);
            await ref.read(attemptHistoryProvider.future).catchError((_) => <AttemptHistoryEntry>[]);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Text(
                'Lịch sử làm bài',
                style: AppTheme.heading(
                  size: 30,
                  color: kInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Theo dõi bài đang làm dở và kết quả luyện tập của bạn',
                style: AppTheme.body(size: 14, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 18),
              if (!auth.isLoading && user == null)
                _AuthPromptCard(onLogin: () => context.go('/login'))
              else
                AnimatedSwitcher(
                  duration: motionDuration(context, 220),
                  child: historyAsync.when(
                    loading: () => const _HistoryLoadingView(key: ValueKey('loading')),
                    error: (err, _) => _HistoryErrorView(
                      key: const ValueKey('error'),
                      message: 'Không tải được lịch sử làm bài. Vui lòng thử lại.',
                      onRetry: () => ref.invalidate(attemptHistoryProvider),
                    ),
                    data: (entries) => _buildContent(context, entries),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<AttemptHistoryEntry> entries) {
    final inProgressCount = entries.where((e) => e.isInProgress).length;
    final completed = entries.where((e) => !e.isInProgress).toList();
    final scored = completed.where((e) => e.score10 != null).toList();
    final avgScore = scored.isEmpty
        ? null
        : scored.fold<double>(0, (sum, e) => sum + e.score10!) / scored.length;

    final filtered = switch (_filter) {
      _HistoryFilter.all => entries,
      _HistoryFilter.inProgress => entries.where((e) => e.isInProgress).toList(),
      _HistoryFilter.completed => completed,
    };

    return Column(
      key: const ValueKey('data'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // KPI Summary Row
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                label: 'Tổng lượt',
                value: '${entries.length}',
                color: kLink,
                icon: Icons.assignment_turned_in_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                label: 'Đang làm',
                value: '$inProgressCount',
                color: const Color(0xFFD97706),
                icon: Icons.schedule_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                label: 'Điểm TB',
                value: avgScore == null ? '—' : avgScore.toStringAsFixed(1),
                color: const Color(0xFF16A34A),
                icon: Icons.trending_up_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(
                label: 'Tất cả (${entries.length})',
                selected: _filter == _HistoryFilter.all,
                onTap: () => setState(() => _filter = _HistoryFilter.all),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label: 'Đang làm ($inProgressCount)',
                selected: _filter == _HistoryFilter.inProgress,
                onTap: () => setState(() => _filter = _HistoryFilter.inProgress),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label: 'Đã hoàn thành (${completed.length})',
                selected: _filter == _HistoryFilter.completed,
                onTap: () => setState(() => _filter = _HistoryFilter.completed),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (filtered.isEmpty)
          _HistoryEmptyView(
            filtered: _filter != _HistoryFilter.all,
            onExplore: () => context.go('/learn'),
            onResetFilter: () => setState(() => _filter = _HistoryFilter.all),
          )
        else
          for (var i = 0; i < filtered.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            StaggeredFadeSlide(
              index: i,
              child: _HistoryCard(
                entry: filtered[i],
                onOpen: () {
                  final e = filtered[i];
                  if (e.isInProgress) {
                    if (e.quizId > 0) {
                      context.push('/exams/${e.quizId}');
                    } else {
                      context.go('/learn');
                    }
                  } else {
                    context.push(
                      '/attempts/${e.attemptId}/result',
                      extra: QuizResultArgs(
                        quizId: e.quizId > 0 ? e.quizId : null,
                        quizTitle: e.title,
                        subject: e.subject,
                        startedAt: e.startedAt,
                        submittedAt: e.submittedAt,
                        durationSeconds: e.durationSeconds,
                      ),
                    );
                  }
                },
              ),
            ),
          ],
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTheme.heading2(
              size: 20,
              color: kInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: AppTheme.body(size: 11, color: const Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: motionDuration(context, 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? kLink : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? kLink : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: AppTheme.heading(
            size: 12,
            color: selected ? Colors.white : const Color(0xFF475569),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry, required this.onOpen});

  final AttemptHistoryEntry entry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isInProgress = entry.isInProgress;
    final isExpired = entry.status == 'EXPIRED';
    final statusColor = isInProgress
        ? const Color(0xFF92400E)
        : isExpired
        ? const Color(0xFF9F1239)
        : const Color(0xFF166534);
    final statusBg = isInProgress
        ? const Color(0xFFFEF3C7)
        : isExpired
        ? const Color(0xFFFFE4E6)
        : const Color(0xFFDCFCE7);
    final statusLabel = isInProgress
        ? 'Đang làm dở'
        : isExpired
        ? 'Hết giờ'
        : 'Đã nộp bài';

    final subjectStyle = entry.subject != null
        ? styleForSubject(entry.subject!)
        : null;
    final progress = entry.totalCount <= 0
        ? 0.0
        : (entry.answeredCount / entry.totalCount).clamp(0.0, 1.0);

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5EAF2)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (entry.subject != null && entry.subject!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: subjectStyle?.chip ?? const Color(0xFFE8F0FF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        entry.subject!,
                        style: AppTheme.body(
                          size: 11,
                          color: subjectStyle?.chipText ?? kLink,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      statusLabel,
                      style: AppTheme.body(
                        size: 11,
                        color: statusColor,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    formatDateTimeVi(entry.sortTime),
                    style: AppTheme.body(
                      size: 11,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.heading(
                  size: 16,
                  color: kInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (isInProgress) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Đã làm ${entry.answeredCount}/${entry.totalCount} câu',
                      style: AppTheme.body(
                        size: 12,
                        color: const Color(0xFF475569),
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: AppTheme.heading(
                        size: 12,
                        color: kIndigo,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: const AlwaysStoppedAnimation(kIndigo),
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${(entry.score10 ?? 0).toStringAsFixed(1)}/10',
                            style: AppTheme.heading2(
                              size: 18,
                              color: const Color(0xFF0B6FA4),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (entry.correctCount != null)
                            Text(
                              '${entry.correctCount}/${entry.totalCount} câu đúng (${accuracyPercent(entry.correctCount!, entry.totalCount)}%)',
                              style: AppTheme.body(
                                size: 12,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          if (entry.durationSeconds != null)
                            Text(
                              '· ${formatDurationVi(Duration(seconds: entry.durationSeconds!))}',
                              style: AppTheme.body(
                                size: 12,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF94A3B8),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryLoadingView extends StatelessWidget {
  const _HistoryLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Container(
            height: 104,
            decoration: BoxDecoration(
              color: const Color(0xFFE8EEF7),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ],
      ],
    );
  }
}

class _HistoryErrorView extends StatelessWidget {
  const _HistoryErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: Color(0xFFE11D48),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTheme.body(size: 14, color: const Color(0xFF475569)),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}

class _HistoryEmptyView extends StatelessWidget {
  const _HistoryEmptyView({
    required this.filtered,
    required this.onExplore,
    required this.onResetFilter,
  });

  final bool filtered;
  final VoidCallback onExplore;
  final VoidCallback onResetFilter;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.history_rounded,
            size: 44,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 12),
          Text(
            filtered
                ? 'Không có bài làm trong mục lọc này'
                : 'Chưa có lịch sử làm bài',
            textAlign: TextAlign.center,
            style: AppTheme.heading(size: 16, color: kInk),
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'Chuyển về mục Tất cả để xem toàn bộ lượt làm bài.'
                : 'Chọn một đề luyện tập để bắt đầu và lưu kết quả tự động.',
            textAlign: TextAlign.center,
            style: AppTheme.body(size: 13, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: filtered ? onResetFilter : onExplore,
            child: Text(filtered ? 'Xem tất cả' : 'Khám phá đề luyện tập'),
          ),
        ],
      ),
    );
  }
}

class _AuthPromptCard extends StatelessWidget {
  const _AuthPromptCard({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: Column(
        children: [
          const Icon(Icons.lock_outline_rounded, size: 40, color: kLink),
          const SizedBox(height: 10),
          Text(
            'Đăng nhập để xem lịch sử làm bài',
            style: AppTheme.heading(size: 16, color: kInk),
          ),
          const SizedBox(height: 6),
          Text(
            'Tiến độ làm bài và điểm số của bạn được đồng bộ theo tài khoản EduQuiz.',
            textAlign: TextAlign.center,
            style: AppTheme.body(size: 13, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onLogin,
            child: const Text('Đăng nhập ngay'),
          ),
        ],
      ),
    );
  }
}
