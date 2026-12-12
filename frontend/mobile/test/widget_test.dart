import 'package:eduquiz/core/router/app_router.dart';
import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/auth/data/auth_models.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/exam/data/exams_repository.dart';
import 'package:eduquiz/features/exam/data/quiz_grading.dart';
import 'package:eduquiz/features/exam/data/quiz_play_repository.dart';
import 'package:eduquiz/features/exam/presentation/quiz_result_page.dart';
import 'package:eduquiz/features/exam/presentation/quiz_review_page.dart';
import 'package:eduquiz/features/exam/widgets/exam_card.dart';
import 'package:eduquiz/features/history/data/history_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthController extends AuthController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
    id: '1',
    name: 'Học viên Test',
    email: 'student@eduquiz.local',
  );
}

void main() {
  group('quiz_grading exact set checks', () {
    test('SINGLE_CHOICE evaluates exact match and rejects wrong/empty', () {
      expect(isAnswerSetCorrect([10], [10]), isTrue);
      expect(isAnswerSetCorrect([11], [10]), isFalse);
      expect(isAnswerSetCorrect([], [10]), isFalse);
    });

    test('MULTIPLE_CHOICE checks exact set equality regardless of order', () {
      expect(isAnswerSetCorrect([3, 1], [1, 3]), isTrue);
      expect(isAnswerSetCorrect([1], [1, 3]), isFalse); // partial
      expect(isAnswerSetCorrect([1, 2, 3], [1, 3]), isFalse); // extra wrong
      expect(isAnswerSetCorrect([1, 1], [1, 3]), isFalse); // duplicate
    });

    test('TRUE_FALSE inference and grading', () {
      const tfQ = ResultQuestion(
        questionId: 1,
        content: '2 + 2 = 4 là đúng hay sai?',
        options: [
          PlayOption(id: 1, content: 'Đúng'),
          PlayOption(id: 2, content: 'Sai'),
        ],
        selectedOptionIds: [1],
        correctOptionIds: [1],
        correct: true,
      );
      expect(inferQuestionKind(tfQ), QuestionKind.trueFalse);
      expect(evaluateQuestionCorrect(tfQ), isTrue);
    });

    test('accuracy, duration, and performance tiers', () {
      expect(accuracyPercent(7, 10), 70);
      expect(accuracyPercent(0, 0), 0);
      expect(formatDurationVi(const Duration(minutes: 4, seconds: 15)), '4 phút 15 giây');
      expect(formatDurationVi(null), 'Chưa ghi nhận');
      expect(
        evaluateResultPerformance(
          score10: 9.0,
          accuracyPct: 90,
          wrongCount: 1,
          unansweredCount: 0,
        ).levelLabel,
        'Xuất sắc',
      );
    });
  });

  group('Result and Review screens', () {
    const sampleResult = PlayResult(
      attemptId: 42,
      status: 'SUBMITTED',
      correctCount: 1,
      totalCount: 3,
      score: 1,
      totalScore: 3,
      score10: 3.3,
      questions: [
        ResultQuestion(
          questionId: 101,
          content: 'Câu hỏi một đáp án: 1 + 1 = ?',
          options: [
            PlayOption(id: 1, content: '2'),
            PlayOption(id: 2, content: '3'),
          ],
          selectedOptionIds: [1],
          correctOptionIds: [1],
          correct: true,
          explanation: '1 cộng 1 bằng 2.',
        ),
        ResultQuestion(
          questionId: 102,
          content: 'Câu nhiều đáp án: Chọn các số chẵn',
          options: [
            PlayOption(id: 3, content: '2'),
            PlayOption(id: 4, content: '3'),
            PlayOption(id: 5, content: '4'),
          ],
          selectedOptionIds: [3], // partial selection -> wrong!
          correctOptionIds: [3, 5],
          correct: false,
          explanation: null, // Backend did not provide explanation -> must NOT fabricate
        ),
        ResultQuestion(
          questionId: 103,
          content: 'Câu Đúng/Sai bỏ qua: Trái đất hình cầu',
          options: [
            PlayOption(id: 6, content: 'Đúng'),
            PlayOption(id: 7, content: 'Sai'),
          ],
          selectedOptionIds: [],
          correctOptionIds: [6],
          correct: false,
        ),
      ],
    );

    testWidgets('QuizResultPage displays real stats and action buttons on small screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: QuizResultPage(
              attemptId: 42,
              args: QuizResultArgs(
                initial: sampleResult,
                quizId: 7,
                quizTitle: 'Đề kiểm tra Toán',
                subject: 'Toán',
                durationSeconds: 125,
                submittedAt: DateTime(2026, 12, 11, 14, 30),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Đề kiểm tra Toán'), findsOneWidget);
      expect(find.text('3.3'), findsOneWidget);
      expect(find.text('Câu đúng'), findsOneWidget);
      expect(find.text('Câu sai'), findsOneWidget);
      expect(find.text('Bỏ qua'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('2 phút 5 giây'), 200);
      expect(find.text('2 phút 5 giây'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Xem lại đáp án'), 200);
      expect(find.text('Xem lại đáp án'), findsOneWidget);
      expect(find.text('Làm lại bài thi'), findsOneWidget);
      expect(find.text('Trang chủ'), findsOneWidget);
    });

    testWidgets('QuizReviewPage handles SINGLE, MULTIPLE, TRUE_FALSE and respects null explanation', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const QuizReviewPage(
              attemptId: 42,
              args: QuizReviewArgs(
                result: sampleResult,
                quizTitle: 'Đề kiểm tra Toán',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tất cả (3)'), findsOneWidget);
      expect(find.text('Đúng (1)'), findsOneWidget);
      expect(find.text('Sai (1)'), findsOneWidget);
      expect(find.text('Bỏ qua (1)'), findsOneWidget);

      // Q1 explanation exists
      expect(find.text('1 cộng 1 bằng 2.'), findsOneWidget);

      // Filter to Wrong -> Q2 (partial MULTIPLE_CHOICE) with no fabricated explanation
      await tester.tap(find.text('Sai (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Nhiều đáp án'), findsOneWidget);
      expect(find.text('Chưa đúng'), findsOneWidget);
      expect(find.text('Giải thích'), findsNothing);

      // Filter to Unanswered -> Q3 (TRUE_FALSE)
      await tester.tap(find.text('Bỏ qua (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Đúng / Sai'), findsOneWidget);
      expect(find.textContaining('Chưa chọn'), findsOneWidget);
    });
  });

  group('GoRouter /learn, /history, and 404 navigation', () {
    testWidgets('Navigates cleanly to /learn, /history, and 404 fallback', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_FakeAuthController.new),
            examsProvider.overrideWith(
              (ref, q) async => const ExamPage(
                items: [
                  ExamItem(
                    id: 1,
                    title: 'Đề Toán luyện tập',
                    subject: 'Toán',
                    questions: 20,
                    minutes: 30,
                    rating: '4,8',
                    ratingCount: '120',
                    plays: '1,2k',
                  ),
                ],
                page: 0,
                size: 10,
                totalPages: 1,
                totalElements: 1,
              ),
            ),
            attemptHistoryProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: appRouter,
          ),
        ),
      );

      appRouter.go('/learn');
      await tester.pumpAndSettle();
      expect(find.text('Luyện tập'), findsOneWidget);
      expect(find.text('Đề Toán luyện tập'), findsOneWidget);

      appRouter.go('/history');
      await tester.pumpAndSettle();
      expect(find.text('Lịch sử làm bài'), findsOneWidget);
      expect(find.text('Chưa có lịch sử làm bài'), findsOneWidget);

      appRouter.go('/non-existent-route');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy trang'), findsOneWidget);
    });
  });
}
