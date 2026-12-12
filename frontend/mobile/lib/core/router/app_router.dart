import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/auth/presentation/login_page.dart';
import 'package:eduquiz/features/auth/presentation/splash_page.dart';
import 'package:eduquiz/features/exam/data/quiz_play_repository.dart';
import 'package:eduquiz/features/exam/presentation/exam_detail_page.dart';
import 'package:eduquiz/features/exam/presentation/exam_page.dart';
import 'package:eduquiz/features/exam/presentation/exam_play_page.dart';
import 'package:eduquiz/features/exam/presentation/quiz_result_page.dart';
import 'package:eduquiz/features/exam/presentation/quiz_review_page.dart';
import 'package:eduquiz/features/exam/widgets/exam_card.dart';
import 'package:eduquiz/features/fishing/domain/fishing_models.dart';
import 'package:eduquiz/features/fishing/presentation/fishing_game_screen.dart';
import 'package:eduquiz/features/history/presentation/history_page.dart';
import 'package:eduquiz/features/home/presentation/home_page.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:eduquiz/features/onboarding/presentation/onboarding_page.dart';
import 'package:eduquiz/features/profile/presentation/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

final appRouter = GoRouter(
  initialLocation: '/splash',
  errorBuilder: (context, state) => _NotFoundScreen(location: state.uri.path),
  routes: [
    GoRoute(
      path: '/splash',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: const SplashPage(),
      ),
    ),
    GoRoute(
      path: '/onboarding',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: const OnboardingPage(),
      ),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: const LoginPage(),
      ),
    ),
    GoRoute(
      path: '/home',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: const HomePage(),
        durationMs: 200,
      ),
    ),
    GoRoute(
      path: '/learn',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: ExamsPage(
          isLearnTab: true,
          initialSubject: state.uri.queryParameters['subject'],
        ),
        durationMs: 200,
      ),
    ),
    GoRoute(
      path: '/exam',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: ExamsPage(
          isLearnTab: false,
          initialSubject: state.uri.queryParameters['subject'],
        ),
        durationMs: 200,
      ),
    ),
    GoRoute(
      path: '/exams',
      redirect: (_, state) {
        final q = state.uri.query;
        return q.isEmpty ? '/exam' : '/exam?$q';
      },
    ),
    GoRoute(
      path: '/history',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: const HistoryPage(),
        durationMs: 200,
      ),
    ),
    GoRoute(
      path: '/profile',
      pageBuilder: (_, state) => buildAppTransitionPage(
        key: state.pageKey,
        child: const ProfilePage(),
        durationMs: 200,
      ),
    ),
    GoRoute(
      path: '/exams/:id',
      pageBuilder: (_, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return buildAppTransitionPage(
            key: state.pageKey,
            child: _NotFoundScreen(location: state.uri.path),
          );
        }
        final extra = state.extra;
        return buildAppTransitionPage(
          key: state.pageKey,
          type: AppPageTransitionType.fadeSlideRight,
          child: ExamDetailPage(
            examId: id,
            initial: extra is ExamItem ? extra : null,
          ),
        );
      },
    ),
    GoRoute(
      path: '/exams/:id/play',
      pageBuilder: (_, state) {
        final routeQuizId = int.tryParse(state.pathParameters['id'] ?? '');
        final extra = state.extra;
        if (extra is ExamPlayArgs) {
          return buildAppTransitionPage(
            key: state.pageKey,
            type: AppPageTransitionType.fadeSlideRight,
            child: ExamPlayPage(
              attempt: extra.attempt,
              quizId: extra.quizId ?? routeQuizId,
              quizTitle: extra.quizTitle,
              subject: extra.subject,
              startedAt: extra.startedAt,
            ),
          );
        }
        if (extra is PlayAttempt) {
          return buildAppTransitionPage(
            key: state.pageKey,
            type: AppPageTransitionType.fadeSlideRight,
            child: ExamPlayPage(attempt: extra, quizId: routeQuizId),
          );
        }
        return buildAppTransitionPage(
          key: state.pageKey,
          child: _NotFoundScreen(
            location: state.uri.path,
            message: 'Thiếu dữ liệu phiên làm bài. Vui lòng chọn đề và bắt đầu lại.',
          ),
        );
      },
    ),
    GoRoute(
      path: '/exams/:id/fishing',
      pageBuilder: (_, state) {
        final extra = state.extra;
        if (extra is FishingGameArgs) {
          final questions = FishingQuestion.fromPlayQuestions(
            extra.attempt.questions,
          );
          return buildAppTransitionPage(
            key: state.pageKey,
            type: AppPageTransitionType.fadeScale,
            durationMs: 240,
            child: FishingGameScreen(
              attemptId: extra.attempt.attemptId,
              quizTitle: extra.quizTitle,
              questions: questions,
            ),
          );
        }
        return buildAppTransitionPage(
          key: state.pageKey,
          child: _NotFoundScreen(
            location: state.uri.path,
            message: 'Thiếu dữ liệu câu hỏi Bắn cá. Vui lòng chọn đề thi để bắt đầu.',
          ),
        );
      },
    ),
    GoRoute(
      path: '/attempts/:id/result',
      pageBuilder: (_, state) => _buildResultPage(state),
    ),
    GoRoute(
      path: '/result/:id',
      pageBuilder: (_, state) => _buildResultPage(state),
    ),
    GoRoute(
      path: '/attempts/:id/review',
      pageBuilder: (_, state) => _buildReviewPage(state),
    ),
    GoRoute(
      path: '/result/:id/review',
      pageBuilder: (_, state) => _buildReviewPage(state),
    ),
  ],
);

CustomTransitionPage<void> _buildResultPage(GoRouterState state) {
  final id = int.tryParse(state.pathParameters['id'] ?? '');
  if (id == null) {
    return buildAppTransitionPage(
      key: state.pageKey,
      child: _NotFoundScreen(location: state.uri.path),
    );
  }
  final extra = state.extra;
  return buildAppTransitionPage(
    key: state.pageKey,
    type: AppPageTransitionType.fadeScale,
    durationMs: 240,
    child: QuizResultPage(
      attemptId: id,
      initial: extra is PlayResult ? extra : null,
      args: extra is QuizResultArgs ? extra : null,
    ),
  );
}

CustomTransitionPage<void> _buildReviewPage(GoRouterState state) {
  final id = int.tryParse(state.pathParameters['id'] ?? '');
  if (id == null) {
    return buildAppTransitionPage(
      key: state.pageKey,
      child: _NotFoundScreen(location: state.uri.path),
    );
  }
  final extra = state.extra;
  return buildAppTransitionPage(
    key: state.pageKey,
    type: AppPageTransitionType.fadeSlideRight,
    child: QuizReviewPage(
      attemptId: id,
      args: extra is QuizReviewArgs
          ? extra
          : extra is PlayResult
          ? QuizReviewArgs(result: extra)
          : null,
    ),
  );
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.location, this.message});

  final String location;
  final String? message;

  @override
  Widget build(BuildContext context) {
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
                  Icons.explore_off_rounded,
                  size: 52,
                  color: kLink,
                ),
                const SizedBox(height: 14),
                Text(
                  'Không tìm thấy trang',
                  style: AppTheme.heading(size: 20, color: kInk),
                ),
                const SizedBox(height: 8),
                Text(
                  message ?? 'Đường dẫn "$location" không tồn tại trong ứng dụng.',
                  textAlign: TextAlign.center,
                  style: AppTheme.body(size: 14, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Về trang chủ'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.go('/learn'),
                  child: const Text('Đi tới Luyện tập'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
