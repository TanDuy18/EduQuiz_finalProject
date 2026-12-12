import 'dart:math';

import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/exam/data/quiz_play_repository.dart';
import 'package:eduquiz/features/exam/widgets/exam_card.dart';
import 'package:eduquiz/features/fishing/domain/fishing_models.dart';
import 'package:eduquiz/features/fishing/presentation/fishing_game_controller.dart';
import 'package:eduquiz/features/fishing/presentation/fishing_game_screen.dart';
import 'package:eduquiz/features/home/widgets/home_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<PlayQuestion> _sampleBackendQuestions() => const [
  PlayQuestion(
    id: 1,
    content: 'Thủ đô của Việt Nam là gì?',
    type: 'SINGLE_CHOICE',
    multiple: false,
    options: [
      PlayOption(id: 11, content: 'Hà Nội'),
      PlayOption(id: 12, content: 'Đà Nẵng'),
      PlayOption(id: 13, content: 'TP.HCM'),
      PlayOption(id: 14, content: 'Hải Phòng'),
    ],
    selectedOptionIds: {},
    correctIndexes: [0],
    explanation: 'Hà Nội là thủ đô của nước CHXHCN Việt Nam.',
  ),
  PlayQuestion(
    id: 2,
    content: '2 + 2 = 4 là Đúng hay Sai?',
    type: 'TRUE_FALSE',
    multiple: false,
    options: [
      PlayOption(id: 21, content: 'Đúng'),
      PlayOption(id: 22, content: 'Sai'),
    ],
    selectedOptionIds: {},
    correctIndexes: [0],
  ),
  PlayQuestion(
    id: 3,
    content: 'Chọn các số nguyên tố nhỏ hơn 5',
    type: 'MULTIPLE_CHOICE',
    multiple: true,
    options: [
      PlayOption(id: 31, content: '2'),
      PlayOption(id: 32, content: '3'),
      PlayOption(id: 33, content: '4'),
    ],
    selectedOptionIds: {},
    correctIndexes: [0, 1],
  ),
  // Invalid question (missing correctIndexes) -> must be filtered out
  PlayQuestion(
    id: 4,
    content: 'Câu lỗi không có đáp án đúng',
    type: 'SINGLE_CHOICE',
    multiple: false,
    options: [
      PlayOption(id: 41, content: 'A'),
      PlayOption(id: 42, content: 'B'),
    ],
    selectedOptionIds: {},
    correctIndexes: null,
  ),
];

void main() {
  group('Part 1: Zero Bottom Overflow regression tests', () {
    testWidgets(
      'ContinueList and ExamCard render with zero overflow on 360px screen at 1.0x and 1.25x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        for (final scale in [1.0, 1.25]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(360, 740),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: ListView(
                    padding: const EdgeInsets.all(16),
                    children: const [
                      ContinueList(
                        items: [
                          ContinueItem(
                            'Đề thi thử THPT Quốc gia 2025 môn Toán',
                            12,
                            50,
                            '5 phút trước',
                            attemptId: 1,
                            quizId: 10,
                          ),
                        ],
                      ),
                      SizedBox(height: 16),
                      ExamCard(
                        exam: ExamItem(
                          id: 10,
                          title: 'Đề thi thử THPT Quốc gia 2025',
                          subject: 'Hoá học',
                          questions: 40,
                          minutes: 50,
                          rating: '4,9',
                          ratingCount: '2.1k',
                          plays: '18,5k',
                          popular: true,
                          visibility: 'ASSIGNED',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('Part 2: Fishing Game models, scoring, and controller logic', () {
    test('fromPlayQuestions filters invalid, deduplicates, and shuffles', () {
      final raw = [
        ..._sampleBackendQuestions(),
        const PlayQuestion(
          id: 5,
          content: 'Câu trùng đáp án',
          type: 'SINGLE_CHOICE',
          multiple: false,
          options: [
            PlayOption(id: 51, content: 'A'),
            PlayOption(id: 52, content: 'a '), // duplicate
            PlayOption(id: 53, content: 'B'),
          ],
          selectedOptionIds: {},
          correctIndexes: [0],
        ),
      ];
      final qs = FishingQuestion.fromPlayQuestions(raw, random: Random(7));
      expect(qs.length, 4); // invalid q4 dropped
      final dedupQ = qs.firstWhere((q) => q.questionId == 5);
      expect(dedupQ.options.length, 2); // duplicate removed
    });

    test('FishingScoring increases with combo and remaining time', () {
      final first = FishingScoring.pointsForCorrect(
        nextCombo: 1,
        remainingTimeRatio: 1.0,
      );
      final second = FishingScoring.pointsForCorrect(
        nextCombo: 2,
        remainingTimeRatio: 1.0,
      );
      final slow = FishingScoring.pointsForCorrect(
        nextCombo: 1,
        remainingTimeRatio: 0.0,
      );
      expect(first, 130); // 100 base + 0 combo + 30 speed
      expect(second, 155); // 100 base + 25 combo + 30 speed
      expect(slow, 100);
    });

    test('Controller enforces lives, combo, turn lock, MULTIPLE_CHOICE, and replay', () async {
      final qs = FishingQuestion.fromPlayQuestions(
        _sampleBackendQuestions(),
        random: Random(1),
      );
      final ctrl = FishingGameController(
        questions: qs,
        secondsPerQuestion: 10,
        turnTransitionDelay: const Duration(milliseconds: 20),
      );
      ctrl.start();

      // Q1 (SINGLE_CHOICE): tap correct -> score > 0, combo = 1, turn locked
      final q1Correct = ctrl.currentQuestion!.correctOptionIds.first;
      final q1Wrong = ctrl.currentQuestion!.options
          .firstWhere((o) => !o.isCorrect)
          .id;
      ctrl.selectFish(q1Correct);
      expect(ctrl.isTurnLocked, isTrue);
      expect(ctrl.combo, 1);
      expect(ctrl.score, greaterThan(0));
      final scoreAfterQ1 = ctrl.score;

      // Second tap in same turn must be ignored
      ctrl.selectFish(q1Wrong);
      expect(ctrl.lives, 3);
      expect(ctrl.score, scoreAfterQ1);

      // Advance to Q2 (TRUE_FALSE)
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.currentIndex, 1);
      expect(ctrl.isTurnLocked, isFalse);

      // Q2: tap wrong -> lose 1 life, reset combo
      final q2Wrong = ctrl.currentQuestion!.options
          .firstWhere((o) => !o.isCorrect)
          .id;
      ctrl.selectFish(q2Wrong);
      expect(ctrl.lives, 2);
      expect(ctrl.combo, 0);
      expect(ctrl.lastOutcome, FishingTurnOutcome.wrong);

      // Advance to Q3 (MULTIPLE_CHOICE: requires BOTH correct options 31 & 32)
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.currentIndex, 2);
      final q3CorrectList = ctrl.currentQuestion!.correctOptionIds.toList();
      ctrl.selectFish(q3CorrectList[0]);
      // Still waiting for second correct fish
      expect(ctrl.isTurnLocked, isFalse);
      ctrl.selectFish(q3CorrectList[1]);
      expect(ctrl.isTurnLocked, isTrue);
      expect(ctrl.lastOutcome, FishingTurnOutcome.correct);

      // Advance -> end of game (all 3 questions finished)
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.isFinished, isTrue);
      expect(ctrl.result.correctCount, 2);
      expect(ctrl.result.wrongCount, 1);
      expect(ctrl.result.livesLost, 1);
      expect(ctrl.result.maxCombo, 1);

      // Replay resets everything cleanly
      ctrl.restart(random: Random(2));
      expect(ctrl.isFinished, isFalse);
      expect(ctrl.lives, 3);
      expect(ctrl.score, 0);
      expect(ctrl.combo, 0);
      expect(ctrl.currentIndex, 0);

      ctrl.dispose();
    });

    test('Controller timeout loses 1 life and resets combo', () async {
      final qs = FishingQuestion.fromPlayQuestions(
        _sampleBackendQuestions().take(2).toList(),
        random: Random(3),
      );
      final ctrl = FishingGameController(
        questions: qs,
        secondsPerQuestion: 1,
        turnTransitionDelay: const Duration(milliseconds: 20),
      );
      ctrl.start();

      await Future<void>.delayed(const Duration(milliseconds: 1150));
      expect(ctrl.lives, 2);
      expect(ctrl.combo, 0);
      expect(ctrl.result.timeoutCount, 1);
      expect(ctrl.currentIndex, 1);

      ctrl.dispose();
    });

    testWidgets('FishingGameScreen renders playfield & result cleanly on 360px screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final qs = FishingQuestion.fromPlayQuestions(
        _sampleBackendQuestions().take(1).toList(),
        random: Random(4),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FishingGameScreen(
            attemptId: 99,
            quizTitle: 'Ôn tập Địa lý',
            questions: qs,
            secondsPerQuestion: 15,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Thủ đô của Việt Nam là gì?'), findsOneWidget);
      expect(find.text('Hà Nội'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap correct fish -> should show feedback and transition to GameResultScreen
      await tester.tap(find.text('Hà Nội'));
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Tổng điểm'), findsOneWidget);
      expect(find.text('Chơi lại'), findsOneWidget);
      expect(find.text('Xem lại câu trả lời'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
