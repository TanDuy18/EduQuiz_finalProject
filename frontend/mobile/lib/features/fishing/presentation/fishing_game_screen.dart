import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/exam/data/quiz_play_repository.dart';
import 'package:eduquiz/features/exam/presentation/quiz_review_page.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/fishing_models.dart';
import 'fishing_game_controller.dart';
import 'game_result_screen.dart';
import 'widgets/fish_widget.dart';
import 'widgets/game_status_bar.dart';
import 'widgets/question_panel.dart';

class FishingGameArgs {
  const FishingGameArgs({
    required this.attempt,
    required this.quizId,
    required this.quizTitle,
    this.subject,
  });

  final PlayAttempt attempt;
  final int quizId;
  final String quizTitle;
  final String? subject;
}

/// Main EduQuiz Fishing Mini-Game Screen.
/// Uses real EduQuiz questions from Backend PRACTICE attempt (with correctIndexes & explanations).
class FishingGameScreen extends StatefulWidget {
  const FishingGameScreen({
    super.key,
    required this.attemptId,
    required this.quizTitle,
    required this.questions,
    this.secondsPerQuestion = 18,
  });

  final int attemptId;
  final String quizTitle;
  final List<FishingQuestion> questions;
  final int secondsPerQuestion;

  @override
  State<FishingGameScreen> createState() => _FishingGameScreenState();
}

class _FishingGameScreenState extends State<FishingGameScreen> {
  late final FishingGameController _controller;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    _controller = FishingGameController(
      questions: widget.questions,
      secondsPerQuestion: widget.secondsPerQuestion,
    );
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirmExit() async {
    if (_controller.isFinished) {
      _exitNow();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Thoát mini game Bắn cá?',
          style: AppTheme.heading2(size: 18, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Tiến độ lượt chơi hiện tại sẽ không được lưu.',
          style: AppTheme.body(size: 14, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Chơi tiếp'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              minimumSize: const Size(88, 40),
            ),
            child: const Text('Thoát'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      _exitNow();
    }
  }

  void _exitNow() {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.canPop() ? context.pop() : context.go('/learn');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.hasQuestions) {
      return Scaffold(
        backgroundColor: kPageBg,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.set_meal_rounded,
                    size: 48,
                    color: Color(0xFF0B6FA4),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Đề thi chưa đủ câu hỏi hợp lệ cho Bắn cá',
                    textAlign: TextAlign.center,
                    style: AppTheme.heading(size: 17, color: kInk),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mỗi câu hỏi cần có nội dung, ít nhất 2 đáp án khác nhau và đáp án đúng từ hệ thống.',
                    textAlign: TextAlign.center,
                    style: AppTheme.body(
                      size: 13,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _exitNow,
                    child: const Text('Quay lại'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return PopScope(
          canPop: _allowPop || _controller.isFinished,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmExit();
          },
          child: AnimatedSwitcher(
            duration: motionDuration(context, 260),
            child: _controller.isFinished
                ? GameResultScreen(
                    key: const ValueKey('result'),
                    result: _controller.result,
                    quizTitle: widget.quizTitle,
                    onReplay: () => _controller.restart(),
                    onReview: () {
                      final res = _controller.result;
                      final playResult = res.toPlayResult(widget.attemptId);
                      final types = {
                        for (final r in res.records)
                          r.question.questionId: r.question.type,
                      };
                      context.push(
                        '/attempts/${widget.attemptId}/review',
                        extra: QuizReviewArgs(
                          result: playResult,
                          quizTitle: '${widget.quizTitle} (Bắn cá)',
                          questionTypes: types,
                        ),
                      );
                    },
                    onHome: () => context.go('/home'),
                  )
                : _buildOceanPlayfield(),
          ),
        );
      },
    );
  }

  Widget _buildOceanPlayfield() {
    final q = _controller.currentQuestion!;
    final caughtCorrectCount = _controller.caughtOptionIds
        .where(q.correctOptionIds.contains)
        .length;

    return Scaffold(
      key: const ValueKey('playfield'),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A4D8C),
              Color(0xFF0B6FA4),
              Color(0xFF0284C7),
              Color(0xFF0369A1),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              GameStatusBar(
                score: _controller.score,
                lives: _controller.lives,
                maxLives: _controller.maxLives,
                combo: _controller.combo,
                secondsLeft: _controller.secondsLeft,
                onExit: _confirmExit,
              ),
              QuestionPanel(
                question: q,
                questionIndex: _controller.currentIndex,
                totalQuestions: _controller.questions.length,
                caughtCorrectCount: caughtCorrectCount,
                timeRatio: _controller.timeRatio,
              ),
              Expanded(
                child: FishOceanArena(
                  question: q,
                  caughtOptionIds: _controller.caughtOptionIds,
                  wrongOptionId: _controller.wrongOptionId,
                  isTurnLocked: _controller.isTurnLocked,
                  lastOutcome: _controller.lastOutcome,
                  lastPointsEarned: _controller.lastPointsEarned,
                  combo: _controller.combo,
                  onFishTap: _controller.selectFish,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
