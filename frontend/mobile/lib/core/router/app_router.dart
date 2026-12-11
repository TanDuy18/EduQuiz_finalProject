import 'package:go_router/go_router.dart';

import 'package:flutter/material.dart';

import '../../features/auth/presentation/login_page.dart';

import 'package:eduquiz/features/auth/presentation/splash_page.dart';
import 'package:eduquiz/features/onboarding/presentation/onboarding_page.dart';
import 'package:eduquiz/features/home/presentation/home_page.dart';
import 'package:eduquiz/features/exam/presentation/exam_page.dart';
import 'package:eduquiz/features/exam/presentation/exam_detail_page.dart';
import 'package:eduquiz/features/exam/widgets/exam_card.dart'; // cần cho ExamItem
import 'package:eduquiz/features/exam/presentation/exam_play_page.dart';
import 'package:eduquiz/features/exam/presentation/quiz_result_page.dart';
import '../../features/exam/data/quiz_play_repository.dart';


final appRouter = GoRouter(
  initialLocation: '/splash', // trước đây có thể là '/onboarding' hoặc '/login'
  routes: [
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingPage()),
    GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
    GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
    GoRoute(path: '/home', builder: (_, __) => const HomePage()),
    GoRoute(path: '/exam', builder: (_, __) => const ExamsPage()),
    // Phải đặt TRƯỚC '/exams/:id', nếu không 'mine' bị hiểu là một id.
    GoRoute(
      path: '/exams/:id',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const Scaffold(
            body: Center(child: Text('Đường dẫn không hợp lệ')),
          );
        }
        final extra = state.extra;
        return ExamDetailPage(
          examId: id,
          initial: extra is ExamItem ? extra : null,
        );
      },
    ),
    GoRoute(
      path: '/exams/:id/play',
      builder: (context, state) {
        final attempt = state.extra as PlayAttempt?;
        if (attempt == null) {
          return const Scaffold(
            body: Center(child: Text('Thiếu dữ liệu làm bài')),
          );
        }
        return ExamPlayPage(attempt: attempt);
      },
    ),
    GoRoute(
      path: '/attempts/:id/result',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const Scaffold(
            body: Center(child: Text('Đường dẫn không hợp lệ')),
          );
        }
        final initial = state.extra as PlayResult?;
        return QuizResultPage(attemptId: id, initial: initial);
      },
    ),
  ],
);
