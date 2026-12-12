import 'dart:async';

import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/history/data/history_repository.dart';
import 'package:eduquiz/features/home/data/home_repository.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/quiz_play_repository.dart';
import 'quiz_result_page.dart';

class ExamPlayArgs {
  const ExamPlayArgs({
    required this.attempt,
    this.quizId,
    this.quizTitle,
    this.subject,
    this.startedAt,
  });

  final PlayAttempt attempt;
  final int? quizId;
  final String? quizTitle;
  final String? subject;
  final DateTime? startedAt;
}

const _accent = Color(0xFF0B6FA4);
const _grey = Color(0xFF676767);
const _line = Color(0xFFEAEAEA);
const _amber = Color(0xFFF59E0B);

class ExamPlayPage extends ConsumerStatefulWidget {
  const ExamPlayPage({
    super.key,
    required this.attempt,
    this.quizId,
    this.quizTitle,
    this.subject,
    this.startedAt,
  });

  final PlayAttempt attempt;
  final int? quizId;
  final String? quizTitle;
  final String? subject;
  final DateTime? startedAt;

  @override
  ConsumerState<ExamPlayPage> createState() => _PlayViewState();
}

class _PlayViewState extends ConsumerState<ExamPlayPage> {
  // Map: câu index → tập option index đã chọn (hỗ trợ multiple)
  late final Map<int, Set<int>> _answers;
  final Set<int> _confirmed = {}; // PRACTICE: câu đã "Xác nhận"
  final Set<int> _flags = {};
  final Set<int> _reported = {};
  late final DateTime _startedAt = widget.startedAt ?? DateTime.now();
  int _cur = 0;
  int _slideDir = 1;
  bool _allowPop = false;
  bool _submitting = false;
  Timer? _timer;
  Timer? _saveDebounce;
  int _secondsLeft = 0;

  void _goToQuestion(int next) {
    if (next == _cur || next < 0 || next >= _total) return;
    setState(() {
      _slideDir = next > _cur ? 1 : -1;
      _cur = next;
    });
  }

  PlayAttempt get _attempt => widget.attempt;
  List<PlayQuestion> get _qs => _attempt.questions;
  bool get _practice => _attempt.mode == 'PRACTICE';
  bool get _timed => _attempt.expiresAt != null;
  int get _total => _qs.length;
  int get _unanswered => _total - _answers.length;

  @override
  void initState() {
    super.initState();
    // Khôi phục đáp án đã lưu từ BE (resume)
    _answers = {};
    for (var i = 0; i < _qs.length; i++) {
      final selectedIds = _qs[i].selectedOptionIds;
      if (selectedIds.isEmpty) continue;
      final indices = <int>{};
      for (final optId in selectedIds) {
        final idx = _qs[i].options.indexWhere((o) => o.id == optId);
        if (idx != -1) indices.add(idx);
      }
      if (indices.isNotEmpty) _answers[i] = indices;
    }

    // PRACTICE: đáp án đã lưu → coi như đã confirm (hiện feedback ngay khi resume)
    if (_practice) _confirmed.addAll(_answers.keys);

    // Timer sync với expiresAt từ server
    if (_attempt.expiresAt != null) {
      _tick();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  void _tick() {
    final exp = _attempt.expiresAt;
    if (exp == null) return;
    final remain = exp.difference(DateTime.now()).inSeconds;
    if (remain <= 0) {
      _timer?.cancel();
      if (mounted) setState(() => _secondsLeft = 0);
      _snack('Hết giờ, bài được nộp tự động');
      _submit(force: true);
    } else {
      if (mounted) setState(() => _secondsLeft = remain);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _saveDebounce?.cancel();
    super.dispose();
  }

  // ============ LOGIC ============

  bool _locked(int i) => _practice && _confirmed.contains(i);

  bool get _pendingConfirm =>
      _practice && _answers.containsKey(_cur) && !_confirmed.contains(_cur);

  void _selectOption(int optionIdx) {
    if (_locked(_cur)) return;
    setState(() {
      if (_qs[_cur].multiple) {
        final set = _answers.putIfAbsent(_cur, () => <int>{});
        if (!set.remove(optionIdx)) set.add(optionIdx);
        if (set.isEmpty) _answers.remove(_cur);
      } else {
        _answers[_cur] = {optionIdx};
      }
    });
    _scheduleSave();
  }

  void _confirmCurrent() {
    setState(() => _confirmed.add(_cur));
  }

  List<AnswerItem> _toAnswerItems() {
    final items = <AnswerItem>[];
    for (final entry in _answers.entries) {
      final q = _qs[entry.key];
      final ids = entry.value.map((i) => q.options[i].id).toList();
      items.add(AnswerItem(questionId: q.id, optionIds: ids));
    }
    return items;
  }

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce =
        Timer(const Duration(milliseconds: 500), () => _saveNow());
  }

  Future<void> _saveNow() async {
    try {
      await ref
          .read(quizPlayRepositoryProvider)
          .saveAnswers(_attempt.attemptId, _toAnswerItems());
    } catch (e) {
      debugPrint('[Play] auto-save failed: $e');
    }
  }

  // ============ SUBMIT ============

  Future<void> _submit({bool force = false}) async {
    if (_submitting) return;

    // Confirm nếu còn câu chưa làm
    if (!force && _unanswered > 0) {
      final choice = await _dialogMissingAnswers();
      if (choice == null) return;
      if (choice == -1) {
        // user vẫn nộp
      } else {
        _goToQuestion(choice);
        return;
      }
    }

    setState(() => _submitting = true);
    _timer?.cancel();
    _saveDebounce?.cancel();

    try {
      final result = await ref
          .read(quizPlayRepositoryProvider)
          .submit(_attempt.attemptId, _toAnswerItems());
      final submittedAt = DateTime.now();
      final durationSec = submittedAt
          .difference(_startedAt)
          .inSeconds
          .clamp(1, 86400);
      final userId = ref.read(authControllerProvider).value?.id;
      final answeredCount = result.questions
          .where((q) => q.selectedOptionIds.isNotEmpty)
          .length;

      await ref
          .read(historyRepositoryProvider)
          .recordSubmitted(
            userId: userId,
            entry: AttemptHistoryEntry(
              attemptId: _attempt.attemptId,
              quizId: widget.quizId ?? 0,
              title: widget.quizTitle ?? 'Bài thi #${_attempt.attemptId}',
              subject: widget.subject,
              status: result.status,
              totalCount: result.totalCount,
              answeredCount: answeredCount,
              correctCount: result.correctCount,
              score10: result.score10,
              startedAt: _startedAt,
              submittedAt: submittedAt,
              durationSeconds: durationSec,
            ),
          );
      ref.invalidate(continueItemsProvider);
      ref.invalidate(attemptHistoryProvider);

      if (!mounted) return;
      context.pushReplacement(
        '/attempts/${_attempt.attemptId}/result',
        extra: QuizResultArgs(
          initial: result,
          quizId: widget.quizId,
          quizTitle: widget.quizTitle,
          subject: widget.subject,
          startedAt: _startedAt,
          submittedAt: submittedAt,
          durationSeconds: durationSec,
          questionTypes: {for (final q in _qs) q.id: q.type},
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _snack('Nộp bài thất bại: $e');
    }
  }

  // ============ EXIT ============

  void _snack(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  void _leave() {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.canPop() ? context.pop() : context.go('/exam');
    });
  }

  Future<void> _confirmExit() async {
    final percent = (_answers.length * 100 / _total).round();
    final r = await _dialog(
      title: 'Bạn đang hoàn thành $percent%',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _answers.length / _total,
              minHeight: 8,
              color: _accent,
              backgroundColor: const Color(0xFFE2E8F0),
            ),
          ),
          const SizedBox(height: 8),
          Text('Đã làm ${_answers.length}/$_total câu',
              style: AppTheme.body(size: 13, color: _grey)),
          const SizedBox(height: 12),
          Text('Lưu lại để bạn có thể làm tiếp bất cứ lúc nào.',
              style: AppTheme.body(size: 14, color: const Color(0xFF374151))),
        ],
      ),
      primary: 'Lưu quá trình và thoát',
      primaryValue: 1,
      secondary: 'Tiếp tục làm bài',
      secondaryValue: 0,
    );
    if (r == 1) {
      _saveDebounce?.cancel();
      await _saveNow(); // LƯU THẬT
      if (!mounted) return;
      _snack('Đã lưu quá trình làm bài');
      _timer?.cancel();
      _leave();
    }
  }

  // ============ UI HELPERS ============

  String get _clock {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool get _isCurrentCorrect {
    final correct = _qs[_cur].correctIndexes;
    if (correct == null || correct.isEmpty) return false;
    final chosen = _answers[_cur] ?? {};
    return chosen.length == correct.length && chosen.containsAll(correct);
  }

  List<String> get _correctLetters {
    final correct = _qs[_cur].correctIndexes ?? [];
    return correct.map((i) => String.fromCharCode(65 + i)).toList();
  }

  _OptState _optionState(int i) {
    final chosen = _answers[_cur] ?? {};
    if (_locked(_cur)) {
      final correct = _qs[_cur].correctIndexes ?? [];
      if (correct.contains(i)) return _OptState.correct;
      if (chosen.contains(i)) return _OptState.wrong;
      return _OptState.normal;
    }
    return chosen.contains(i) ? _OptState.selected : _OptState.normal;
  }

  // ============ BUILD ============

  @override
  Widget build(BuildContext context) {
    final q = _qs[_cur];
    final flagged = _flags.contains(_cur);
    final isLast = _cur == _total - 1;

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: kPageBg,
        body: SafeArea(
          child: Column(
            children: [
              // TOP BAR
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: 'Thoát',
                          onPressed: _confirmExit,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _timed
                                ? Icons.schedule_rounded
                                : Icons.all_inclusive_rounded,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _timed ? _clock : 'Luyện tập',
                            style: AppTheme.heading2(
                                size: 16, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _submitting ? null : () => _submit(),
                          child: Text(
                            'Nộp bài',
                            style: AppTheme.heading(
                                size: 14,
                                color: _accent,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // PROGRESS
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Câu ${_cur + 1} / $_total',
                            style: AppTheme.body(size: 12, color: _grey)),
                        Text('Đã làm ${_answers.length}/$_total',
                            style: AppTheme.body(size: 12, color: _grey)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: _total == 0 ? 0 : _answers.length / _total,
                      ),
                      duration: motionDuration(context, 250),
                      curve: Curves.easeOutCubic,
                      builder: (_, value, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 6,
                          color: _accent,
                          backgroundColor: const Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // QUESTION + OPTIONS (AnimatedSwitcher directional slide + fade)
              Expanded(
                child: AnimatedSwitcher(
                  duration: motionDuration(context, 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    if (MediaQuery.disableAnimationsOf(context)) return child;
                    final isIncoming = child.key == ValueKey(_cur);
                    final beginOffset = Offset(
                      isIncoming ? 0.06 * _slideDir : -0.06 * _slideDir,
                      0,
                    );
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: beginOffset,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: ListView(
                    key: ValueKey(_cur),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F4FF),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      'Câu ${_cur + 1}${q.multiple ? ' (nhiều đáp án)' : ''}',
                                      style: AppTheme.heading(
                                        size: 12,
                                        color: _accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: flagged ? 'Bỏ đánh dấu' : 'Đánh dấu',
                                  onPressed: () => setState(
                                    () => flagged
                                        ? _flags.remove(_cur)
                                        : _flags.add(_cur),
                                  ),
                                  style: IconButton.styleFrom(
                                    backgroundColor: flagged
                                        ? const Color(0xFFFEF3C7)
                                        : null,
                                  ),
                                  icon: Icon(
                                    flagged
                                        ? Icons.flag_rounded
                                        : Icons.outlined_flag_rounded,
                                    color: flagged ? _amber : _grey,
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Thêm',
                                  icon: const Icon(
                                    Icons.more_horiz_rounded,
                                    color: _grey,
                                  ),
                                  onSelected: (_) => _report(),
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'report',
                                      enabled: !_reported.contains(_cur),
                                      child: Text(
                                        _reported.contains(_cur)
                                            ? 'Đã báo lỗi câu này'
                                            : 'Báo lỗi câu này',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              q.content,
                              style: AppTheme.heading2(
                                size: 18,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < q.options.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _OptionTile(
                            letter: String.fromCharCode(65 + i),
                            text: q.options[i].content,
                            multiple: q.multiple,
                            state: _optionState(i),
                            onTap: _locked(_cur)
                                ? null
                                : () => _selectOption(i),
                          ),
                        ),
                      AnimatedSwitcher(
                        duration: motionDuration(context, 200),
                        child: _locked(_cur)
                            ? _Feedback(
                                key: ValueKey('fb_$_cur'),
                                correct: _isCurrentCorrect,
                                rightLetters: _correctLetters,
                                explanation: q.explanation,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),

              // BOTTOM BAR
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: _line)),
                ),
                child: Row(
                  children: [
                    Badge(
                      label: Text('${_flags.length}'),
                      isLabelVisible: _flags.isNotEmpty,
                      backgroundColor: const Color(0xFFD97706),
                      child: _SquareButton(
                        tooltip: 'Danh sách câu',
                        icon: Icons.grid_view_rounded,
                        onTap: _openGrid,
                      ),
                    ),
                    const SizedBox(width: 10),
                    _SquareButton(
                      tooltip: 'Câu trước',
                      icon: Icons.chevron_left_rounded,
                      onTap: _cur == 0 ? null : () => _goToQuestion(_cur - 1),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: _pendingConfirm
                            ? FilledButton(
                                onPressed: _confirmCurrent,
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Text(
                                  'Xác nhận đáp án',
                                  style: AppTheme.heading2(
                                    size: 16,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              )
                            : FilledButton(
                                onPressed: _submitting
                                    ? null
                                    : (isLast
                                        ? () => _submit()
                                        : () => _goToQuestion(_cur + 1)),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accent,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_submitting)
                                      const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white),
                                      )
                                    else ...[
                                      Text(
                                        isLast ? 'Nộp bài' : 'Câu sau',
                                        style: AppTheme.heading2(
                                            size: 16,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800),
                                      ),
                                      if (!isLast) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.chevron_right_rounded,
                                            color: Colors.white),
                                      ],
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============ DIALOGS (giữ nguyên cấu trúc, chỉ đổi text) ============

  Future<int?> _dialogMissingAnswers() async {
    final missing = [
      for (var i = 0; i < _total; i++)
        if (!_answers.containsKey(i)) i,
    ];
    final r = await _dialog(
      title: 'Bạn còn ${missing.length} câu chưa làm',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hãy hoàn thành để không bỏ lỡ điểm, hoặc nộp bài ngay nếu bạn muốn.',
            style: AppTheme.body(size: 14, color: const Color(0xFF374151)),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (ctx) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in missing.take(10))
                  ActionChip(
                    label: Text('Câu ${i + 1}'),
                    labelStyle: AppTheme.body(size: 12, color: _accent),
                    backgroundColor: const Color(0xFFE0F4FF),
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onPressed: () => Navigator.of(ctx).pop(i),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text('Nộp rồi sẽ không thể sửa lại bài.',
              style: AppTheme.body(size: 12, color: const Color(0xFF92400E))),
        ],
      ),
      primary: 'Làm tiếp ${missing.length} câu còn lại',
      primaryValue: missing.first,
      secondary: 'Vẫn nộp bài',
      secondaryValue: -1,
    );
    return r;
  }

  Future<int?> _dialog({
    required String title,
    required Widget content,
    required String primary,
    required int primaryValue,
    required String secondary,
    required int secondaryValue,
  }) {
    return showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: AppTheme.heading2(
                      size: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              content,
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(primaryValue),
                style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    shape: const StadiumBorder()),
                child: Text(primary,
                    style: AppTheme.heading2(
                        size: 16,
                        color: Colors.white,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(secondaryValue),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                child: Text(secondary,
                    style: AppTheme.heading2(
                        size: 16,
                        color: const Color(0xFF374151),
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============ GRID ============

  void _openGrid() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Danh sách câu hỏi (${_answers.length}/$_total)',
                      style: AppTheme.heading2(
                        size: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _Legend(color: _accent, text: 'Hiện tại'),
                  _Legend(color: Color(0xFFE0F4FF), text: 'Đã làm'),
                  _Legend(color: Color(0xFFFEF3C7), text: 'Đánh dấu'),
                  _Legend(color: Colors.white, text: 'Chưa làm', border: true),
                ],
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.45,
                ),
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: _total,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemBuilder: (_, idx) => _GridCell(
                    number: idx + 1,
                    current: idx == _cur,
                    flagged: _flags.contains(idx),
                    answered: _answers.containsKey(idx),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _goToQuestion(idx);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============ REPORT ============

  Future<void> _report() async {
    const reasons = [
      'Đáp án sai',
      'Đề bài sai hoặc thiếu',
      'Lỗi chính tả',
      'Công thức hoặc hình bị lỗi',
      'Lý do khác',
    ];
    var picked = 0;
    final note = TextEditingController();
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Báo lỗi câu ${_cur + 1}',
                      style: AppTheme.heading2(
                          size: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  for (var i = 0; i < reasons.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ReasonTile(
                        text: reasons[i],
                        selected: i == picked,
                        onTap: () => setSheet(() => picked = i),
                      ),
                    ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: note,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Mô tả thêm (không bắt buộc)',
                      hintStyle: AppTheme.body(size: 14, color: _grey),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        shape: const StadiumBorder()),
                    child: Text('Gửi báo cáo',
                        style: AppTheme.heading2(
                            size: 16,
                            color: Colors.white,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (sent != true || !mounted) return;
    try {
      await ref.read(quizPlayRepositoryProvider).report(
            widget.quizId ?? 0,
            _qs[_cur].id,
            reasons[picked],
            note.text,
          );
      if (!mounted) return;
      setState(() => _reported.add(_cur));
      _snack('Đã gửi báo lỗi câu ${_cur + 1}.');
    } catch (_) {
      if (mounted) _snack('Chưa gửi được, bạn thử lại sau nhé');
    }
  }
}

// ============ WIDGETS (giữ nguyên) ============


enum _OptState { normal, selected, correct, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
    this.multiple = false,
  });

  final String letter;
  final String text;
  final _OptState state;
  final VoidCallback? onTap;
  final bool multiple;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16A34A);
    const rose = Color(0xFFE11D48);
    final (bg, edge, circle, circleText) = switch (state) {
      _OptState.selected => (const Color(0xFFE0F4FF), _accent, _accent, Colors.white),
      _OptState.correct => (const Color(0xFFDCFCE7), green, green, Colors.white),
      _OptState.wrong => (const Color(0xFFFFE4E6), rose, rose, Colors.white),
      _OptState.normal => (Colors.white, _line, const Color(0xFFEEF2FF), const Color(0xFF3730A3)),
    };
    final emphasized = state != _OptState.normal;
    final tag = switch (state) {
      _OptState.correct => ('Đáp án đúng', const Color(0xFF166534)),
      _OptState.wrong => ('Bạn chọn', const Color(0xFF9F1239)),
      _ => null,
    };

    return Semantics(
      button: true,
      selected: state == _OptState.selected,
      label: 'Đáp án $letter: $text${tag == null ? '' : ', ${tag.$1}'}',
      child: AnimatedContainer(
        duration: motionDuration(context, 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: edge, width: emphasized ? 1.5 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: motionDuration(context, 180),
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(multiple ? 8 : 999),
                        color: circle,
                      ),
                      child: multiple && state == _OptState.selected
                          ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                          : Text(
                              letter,
                              style: AppTheme.heading2(
                                size: 13,
                                color: circleText,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        text,
                        style: AppTheme.body(
                          size: 16,
                          weight: emphasized ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (tag != null)
                      Text(
                        tag.$1,
                        style: AppTheme.heading(
                          size: 12,
                          color: tag.$2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({
    super.key,
    required this.correct,
    required this.rightLetters,
    this.explanation,
  });

  final bool correct;
  final List<String> rightLetters; // Sửa thành List để hỗ trợ câu nhiều đáp án
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    final ex = explanation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: correct ? const Color(0xFFDCFCE7) : const Color(0xFFFFE4E6),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            correct
                ? 'Chính xác! Bạn làm tốt lắm.'
                : 'Chưa đúng, đáp án đúng là ${rightLetters.join(', ')}.',
            style: AppTheme.heading(
              size: 14,
              color: correct ? const Color(0xFF166534) : const Color(0xFF9F1239),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (ex != null && ex.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F4FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Giải thích',
                  style: AppTheme.heading(
                    size: 12,
                    color: _accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(ex, style: AppTheme.body(size: 13, height: 1.5)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.tooltip, required this.icon, this.onTap});

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Tooltip(
            message: tooltip,
            child: SizedBox(
              width: 54,
              height: 52,
              child: Icon(icon, color: const Color(0xFF374151)),
            ),
          ),
        ),
      ),
    );
  }
}

class _GridCell extends StatelessWidget {
  const _GridCell({
    required this.number,
    required this.current,
    required this.flagged,
    required this.answered,
    required this.onTap,
  });

  final int number;
  final bool current;
  final bool flagged;
  final bool answered;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bg, border, fg;
    if (current) {
      bg = _accent;
      border = _accent;
      fg = Colors.white;
    } else if (flagged) {
      bg = const Color(0xFFFEF3C7);
      border = _amber;
      fg = const Color(0xFF92400E);
    } else if (answered) {
      bg = const Color(0xFFE0F4FF);
      border = const Color(0xFFE0F4FF);
      fg = _accent;
    } else {
      bg = Colors.white;
      border = const Color(0xFFCBD5E1);
      fg = _grey;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Center(
                child: Text(
                  '$number',
                  style: AppTheme.heading2(
                    size: 14,
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          if (flagged)
            const Positioned(
              top: 5,
              right: 5,
              child: CircleAvatar(radius: 3.5, backgroundColor: _amber),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text, this.border = false});

  final Color color;
  final String text;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: border ? Border.all(color: const Color(0xFFCBD5E1)) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(text, style: AppTheme.body(size: 12, color: _grey)),
      ],
    );
  }
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFE0F4FF) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? _accent : const Color(0xFFE2E8F0),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? _accent : const Color(0xFFCBD5E1),
                    width: 2,
                  ),
                ),
                child: selected
                    ? const Center(
                        child: CircleAvatar(
                          radius: 4.5,
                          backgroundColor: _accent,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Text(
                text,
                style: AppTheme.body(
                  size: 15,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
