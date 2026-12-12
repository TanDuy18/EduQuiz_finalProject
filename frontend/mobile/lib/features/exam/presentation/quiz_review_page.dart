import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/app_back_button.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/quiz_grading.dart';
import '../data/quiz_play_repository.dart';
import 'quiz_result_page.dart';

class QuizReviewArgs {
  const QuizReviewArgs({
    required this.result,
    this.quizTitle,
    this.questionTypes,
  });

  final PlayResult result;
  final String? quizTitle;
  final Map<int, String>? questionTypes;
}

enum _ReviewFilter { all, correct, wrong, unanswered }

class QuizReviewPage extends ConsumerStatefulWidget {
  const QuizReviewPage({
    super.key,
    required this.attemptId,
    this.args,
  });

  final int attemptId;
  final QuizReviewArgs? args;

  @override
  ConsumerState<QuizReviewPage> createState() => _QuizReviewPageState();
}

class _QuizReviewPageState extends ConsumerState<QuizReviewPage> {
  _ReviewFilter _filter = _ReviewFilter.all;

  @override
  Widget build(BuildContext context) {
    final direct = widget.args?.result;
    if (direct != null) {
      return _buildBody(
        context,
        direct,
        quizTitle: widget.args?.quizTitle,
        questionTypes: widget.args?.questionTypes,
      );
    }

    final resultAsync = ref.watch(attemptResultProvider(widget.attemptId));
    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: resultAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 40,
                    color: Color(0xFFE11D48),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Không tải được chi tiết đáp án',
                    style: AppTheme.heading(size: 16, color: kInk),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(attemptResultProvider(widget.attemptId)),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          ),
          data: (fetched) => _buildBody(context, fetched),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    PlayResult result, {
    String? quizTitle,
    Map<int, String>? questionTypes,
  }) {
    final indexed = [
      for (var i = 0; i < result.questions.length; i++)
        (index: i, question: result.questions[i]),
    ];

    var correctCount = 0;
    var wrongCount = 0;
    var unansweredCount = 0;
    for (final item in indexed) {
      if (item.question.selectedOptionIds.isEmpty) {
        unansweredCount++;
      } else if (evaluateQuestionCorrect(item.question)) {
        correctCount++;
      } else {
        wrongCount++;
      }
    }

    final visible = indexed.where((item) {
      final q = item.question;
      final isUnanswered = q.selectedOptionIds.isEmpty;
      final isCorrect = !isUnanswered && evaluateQuestionCorrect(q);
      return switch (_filter) {
        _ReviewFilter.all => true,
        _ReviewFilter.correct => isCorrect,
        _ReviewFilter.wrong => !isUnanswered && !isCorrect,
        _ReviewFilter.unanswered => isUnanswered,
      };
    }).toList();

    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  AppBackButton(
                    fallback: '/attempts/${widget.attemptId}/result',
                    onTap: () => context.canPop()
                        ? context.pop()
                        : context.go('/attempts/${widget.attemptId}/result'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Xem lại đáp án',
                          style: AppTheme.heading(
                            size: 18,
                            color: kInk,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${quizTitle ?? 'Bài thi #${widget.attemptId}'} · ${result.score10.toStringAsFixed(1)}/10',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.body(
                            size: 12,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Filter Pills
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _ReviewFilterChip(
                    label: 'Tất cả (${result.questions.length})',
                    selected: _filter == _ReviewFilter.all,
                    onTap: () => setState(() => _filter = _ReviewFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _ReviewFilterChip(
                    label: 'Đúng ($correctCount)',
                    selected: _filter == _ReviewFilter.correct,
                    onTap: () =>
                        setState(() => _filter = _ReviewFilter.correct),
                  ),
                  const SizedBox(width: 8),
                  _ReviewFilterChip(
                    label: 'Sai ($wrongCount)',
                    selected: _filter == _ReviewFilter.wrong,
                    onTap: () => setState(() => _filter = _ReviewFilter.wrong),
                  ),
                  const SizedBox(width: 8),
                  _ReviewFilterChip(
                    label: 'Bỏ qua ($unansweredCount)',
                    selected: _filter == _ReviewFilter.unanswered,
                    onTap: () =>
                        setState(() => _filter = _ReviewFilter.unanswered),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Questions List
            Expanded(
              child: AnimatedSwitcher(
                duration: motionDuration(context, 200),
                child: visible.isEmpty
                    ? Center(
                        key: ValueKey('empty_${_filter.name}'),
                        child: Text(
                          'Không có câu hỏi nào trong nhóm này.',
                          style: AppTheme.body(
                            size: 14,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      )
                    : ListView.separated(
                        key: ValueKey('list_${_filter.name}'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, idx) {
                          final entry = visible[idx];
                          final q = entry.question;
                          final kind = inferQuestionKind(
                            q,
                            explicitType: questionTypes?[q.questionId],
                          );
                          return StaggeredFadeSlide(
                            index: idx,
                            child: _ReviewQuestionCard(
                              questionNumber: entry.index + 1,
                              question: q,
                              kind: kind,
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewFilterChip extends StatelessWidget {
  const _ReviewFilterChip({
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
      child: Center(
        child: AnimatedContainer(
          duration: motionDuration(context, 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0B6FA4) : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? const Color(0xFF0B6FA4)
                  : const Color(0xFFE2E8F0),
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
      ),
    );
  }
}

class _ReviewQuestionCard extends StatelessWidget {
  const _ReviewQuestionCard({
    required this.questionNumber,
    required this.question,
    required this.kind,
  });

  final int questionNumber;
  final ResultQuestion question;
  final QuestionKind kind;

  @override
  Widget build(BuildContext context) {
    final selectedSet = question.selectedOptionIds.toSet();
    final correctSet = question.correctOptionIds.toSet();
    final isUnanswered = selectedSet.isEmpty;
    final isCorrect = !isUnanswered && evaluateQuestionCorrect(question);

    final (statusLabel, statusBg, statusFg, borderAccent) = isUnanswered
        ? (
            'Bỏ qua',
            const Color(0xFFF1F5F9),
            const Color(0xFF475569),
            const Color(0xFFCBD5E1),
          )
        : isCorrect
        ? (
            'Chính xác',
            const Color(0xFFDCFCE7),
            const Color(0xFF166534),
            const Color(0xFF16A34A),
          )
        : (
            'Chưa đúng',
            const Color(0xFFFFE4E6),
            const Color(0xFF9F1239),
            const Color(0xFFE11D48),
          );

    final selectedLetters = <String>[];
    final correctLetters = <String>[];
    for (var i = 0; i < question.options.length; i++) {
      final letter = String.fromCharCode(65 + i);
      final optId = question.options[i].id;
      if (selectedSet.contains(optId)) selectedLetters.add(letter);
      if (correctSet.contains(optId)) correctLetters.add(letter);
    }

    final isMultiple = kind == QuestionKind.multipleChoice;
    final explanation = question.explanation?.trim();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAF2)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: borderAccent, width: 4)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Badges row
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Pill(
                      text: 'Câu $questionNumber',
                      bg: const Color(0xFFE0F4FF),
                      fg: const Color(0xFF0B6FA4),
                    ),
                    _Pill(text: statusLabel, bg: statusBg, fg: statusFg),
                    _Pill(
                      text: questionKindLabel(kind),
                      bg: const Color(0xFFF1F5F9),
                      fg: const Color(0xFF64748B),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Question content
                Text(
                  question.content,
                  style: AppTheme.heading2(
                    size: 16,
                    color: kInk,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),

                // Summary comparison bar
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: AppTheme.body(
                            size: 12,
                            color: const Color(0xFF475569),
                          ),
                          children: [
                            const TextSpan(text: 'Bạn chọn: '),
                            TextSpan(
                              text: selectedLetters.isEmpty
                                  ? 'Chưa chọn'
                                  : selectedLetters.join(', '),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: statusFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          style: AppTheme.body(
                            size: 12,
                            color: const Color(0xFF475569),
                          ),
                          children: [
                            const TextSpan(text: 'Đáp án đúng: '),
                            TextSpan(
                              text: correctLetters.isEmpty
                                  ? '—'
                                  : correctLetters.join(', '),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Options list
                for (var i = 0; i < question.options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _ReviewOptionRow(
                    letter: String.fromCharCode(65 + i),
                    content: question.options[i].content,
                    isSelected: selectedSet.contains(question.options[i].id),
                    isCorrect: correctSet.contains(question.options[i].id),
                    isMultiple: isMultiple,
                  ),
                ],

                // Explanation ONLY when Backend provides one (never fabricated)
                if (explanation != null && explanation.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F4FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Giải thích',
                          style: AppTheme.heading(
                            size: 12,
                            color: const Color(0xFF0B6FA4),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          explanation,
                          style: AppTheme.body(
                            size: 13,
                            color: kInk,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewOptionRow extends StatelessWidget {
  const _ReviewOptionRow({
    required this.letter,
    required this.content,
    required this.isSelected,
    required this.isCorrect,
    required this.isMultiple,
  });

  final String letter;
  final String content;
  final bool isSelected;
  final bool isCorrect;
  final bool isMultiple;

  @override
  Widget build(BuildContext context) {
    final isWrongPick = isSelected && !isCorrect;

    final (bg, border, badgeBg, badgeFg) = isCorrect
        ? (
            const Color(0xFFDCFCE7),
            const Color(0xFF16A34A),
            const Color(0xFF16A34A),
            Colors.white,
          )
        : isWrongPick
        ? (
            const Color(0xFFFFE4E6),
            const Color(0xFFE11D48),
            const Color(0xFFE11D48),
            Colors.white,
          )
        : (
            Colors.white,
            const Color(0xFFE5EAF2),
            const Color(0xFFF1F5F9),
            const Color(0xFF475569),
          );

    final String? tag = isCorrect && isSelected
        ? 'Bạn chọn · Đúng'
        : isCorrect
        ? 'Đáp án đúng'
        : isWrongPick
        ? 'Bạn chọn · Sai'
        : null;

    final Color tagColor = isCorrect
        ? const Color(0xFF166534)
        : const Color(0xFF9F1239);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: border,
          width: (isCorrect || isWrongPick) ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(isMultiple ? 7 : 999),
            ),
            child: Text(
              letter,
              style: AppTheme.heading2(
                size: 12,
                color: badgeFg,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  content,
                  style: AppTheme.body(
                    size: 14,
                    color: kInk,
                    weight: (isCorrect || isWrongPick)
                        ? FontWeight.w600
                        : FontWeight.w400,
                    height: 1.4,
                  ),
                ),
                if (tag != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    tag,
                    style: AppTheme.heading(
                      size: 11,
                      color: tagColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppTheme.heading(
          size: 11,
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
