import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/network/dio_client.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_controller.dart';

void main() {
  runApp(const ProviderScope(child: EduQuizApp()));
}

class EduQuizApp extends ConsumerWidget {
  const EduQuizApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<int>(sessionExpiredProvider, (prev, next) {
      if (prev != null && next > prev) {
        ref.read(authControllerProvider.notifier).signOut();
        appRouter.go('/login');
      }
    });

    return MaterialApp.router(
      title: 'EduQuiz',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: appRouter,
    );
  }
}
