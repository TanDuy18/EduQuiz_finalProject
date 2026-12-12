import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';

import '../../domain/fishing_models.dart';

/// Pinned question card above the ocean arena.
/// Supports long questions via bounded scrolling and AnimatedSwitcher transitions.
class QuestionPanel extends StatelessWidget {
  const QuestionPanel({
    super.key,
    required this.question,
    required this.questionIndex,
    required this.totalQuestions,
    required this.caughtCorrectCount,
    required this.timeRatio,
  });

  final FishingQuestion question;
  final int questionIndex;
  final int totalQuestions;
  final int caughtCorrectCount;
  final double timeRatio;

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final maxPromptH = (screenH * 0.16).clamp(84.0, 148.0);
    final lowTime = timeRatio <= 0.3;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: AnimatedSwitcher(
        duration: motionDuration(context, 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.05),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: Container(
          key: ValueKey('q_${question.questionId}_$questionIndex'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A2A4A).withValues(alpha: 0.16),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Progress + question badges
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F4FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Câu ${questionIndex + 1} / $totalQuestions',
                      style: AppTheme.heading(
                        size: 11,
                        color: const Color(0xFF0B6FA4),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (question.isMultiple)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Bắt $caughtCorrectCount/${question.correctOptionIds.length} cá đúng',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.heading(
                            size: 11,
                            color: const Color(0xFF92400E),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // Scrollable question prompt for long text
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxPromptH),
                child: SingleChildScrollView(
                  child: Text(
                    question.content,
                    style: AppTheme.heading2(
                      size: 15.5,
                      color: kInk,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Smooth time bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: timeRatio),
                  duration: motionDuration(context, 300),
                  builder: (_, val, _) => LinearProgressIndicator(
                    value: val,
                    minHeight: 5,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation(
                      lowTime
                          ? const Color(0xFFE11D48)
                          : const Color(0xFF0EA5E9),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
