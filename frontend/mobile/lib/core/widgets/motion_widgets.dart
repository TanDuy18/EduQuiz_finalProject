import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

enum AppPageTransitionType { fadeSlideUp, fadeSlideRight, fadeScale }

/// Returns Duration.zero when the user enabled Reduce Motion on the device.
Duration motionDuration(BuildContext context, int milliseconds) {
  return MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: milliseconds);
}

/// Reusable GoRouter CustomTransitionPage (180–240ms) honoring Reduce Motion.
CustomTransitionPage<T> buildAppTransitionPage<T>({
  required LocalKey key,
  required Widget child,
  AppPageTransitionType type = AppPageTransitionType.fadeSlideUp,
  int durationMs = 220,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: Duration(milliseconds: durationMs),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return child;
      }

      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );

      switch (type) {
        case AppPageTransitionType.fadeSlideUp:
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        case AppPageTransitionType.fadeSlideRight:
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.06, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        case AppPageTransitionType.fadeScale:
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: child,
            ),
          );
      }
    },
  );
}

/// Single-shot entrance animation (Fade + subtle vertical slide) for cards and list sections.
/// Respects Reduce Motion and caps delay so long lists remain responsive.
class StaggeredFadeSlide extends StatelessWidget {
  const StaggeredFadeSlide({
    super.key,
    required this.child,
    this.index = 0,
    this.offsetY = 12,
    this.durationMs = 240,
  });

  final Widget child;
  final int index;
  final double offsetY;
  final int durationMs;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    final delayMs = (index * 35).clamp(0, 210);
    final totalMs = durationMs + delayMs;
    final startFrac = delayMs / totalMs;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(startFrac, 1.0, curve: Curves.easeOutCubic),
      builder: (context, t, builtChild) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * offsetY),
          child: builtChild,
        ),
      ),
      child: child,
    );
  }
}
