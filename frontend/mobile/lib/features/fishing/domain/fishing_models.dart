import 'dart:math';

import 'package:eduquiz/features/exam/data/quiz_grading.dart';
import 'package:eduquiz/features/exam/data/quiz_play_repository.dart';
import 'package:flutter/material.dart';

class FishPalette {
  const FishPalette({
    required this.body,
    required this.fin,
    required this.stripe,
  });

  final Color body;
  final Color fin;
  final Color stripe;
}

const kFishPalettes = [
  FishPalette(
    body: Color(0xFF38BDF8), // Ocean cyan
    fin: Color(0xFF0284C7),
    stripe: Color(0xFFBAE6FD),
  ),
  FishPalette(
    body: Color(0xFFFB923C), // Clownfish coral orange
    fin: Color(0xFFEA580C),
    stripe: Color(0xFFFFEDD5),
  ),
  FishPalette(
    body: Color(0xFFFACC15), // Tang sunny gold
    fin: Color(0xFFCA8A04),
    stripe: Color(0xFFFEF9C3),
  ),
  FishPalette(
    body: Color(0xFFA78BFA), // Reef violet
    fin: Color(0xFF7C3AED),
    stripe: Color(0xFFEDE9FE),
  ),
];

class FishOption {
  const FishOption({
    required this.id,
    required this.label,
    required this.content,
    required this.isCorrect,
    required this.laneIndex,
    required this.palette,
    required this.movingRight,
    required this.speedFactor,
    required this.phaseOffset,
  });

  final int id;
  final String label; // A, B, C, D
  final String content;
  final bool isCorrect;
  final int laneIndex;
  final FishPalette palette;
  final bool movingRight;
  final double speedFactor;
  final double phaseOffset;
}

class FishingQuestion {
  const FishingQuestion({
    required this.questionId,
    required this.content,
    required this.type,
    required this.options,
    required this.correctOptionIds,
    this.explanation,
  });

  final int questionId;
  final String content;
  final String type; // SINGLE_CHOICE | MULTIPLE_CHOICE | TRUE_FALSE
  final List<FishOption> options;
  final Set<int> correctOptionIds;
  final String? explanation;

  bool get isMultiple =>
      type.toUpperCase() == 'MULTIPLE_CHOICE' && correctOptionIds.length > 1;

  /// Converts real EduQuiz Backend [PlayQuestion] items into sanitized,
  /// deduplicated, shuffled [FishingQuestion] items.
  /// Drops any question lacking content, < 2 unique options, or missing correct answers.
  static List<FishingQuestion> fromPlayQuestions(
    List<PlayQuestion> raw, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final result = <FishingQuestion>[];

    for (final q in raw) {
      final prompt = q.content.trim();
      final correctIdxSet = (q.correctIndexes ?? const <int>[]).toSet();
      if (prompt.isEmpty || q.options.length < 2 || correctIdxSet.isEmpty) {
        continue;
      }

      // Deduplicate options by normalized text while always keeping correct options.
      final uniqueByText = <String, ({PlayOption opt, bool isCorrect})>{};
      for (var i = 0; i < q.options.length; i++) {
        final opt = q.options[i];
        final text = opt.content.trim();
        if (text.isEmpty) continue;
        final key = text.toLowerCase();
        final isCorrect = correctIdxSet.contains(i);
        final existing = uniqueByText[key];
        if (existing == null || (isCorrect && !existing.isCorrect)) {
          uniqueByText[key] = (opt: opt, isCorrect: isCorrect);
        }
      }

      final entries = uniqueByText.values.toList();
      final validCorrectIds = entries
          .where((e) => e.isCorrect)
          .map((e) => e.opt.id)
          .toSet();
      if (entries.length < 2 || validCorrectIds.isEmpty) continue;

      // Shuffle options so the correct fish never stays in a fixed lane.
      entries.shuffle(rng);

      // Assign distinct palettes in shuffled order for visual variety.
      final palettes = List<FishPalette>.from(kFishPalettes)..shuffle(rng);

      final fishOptions = <FishOption>[];
      for (var lane = 0; lane < entries.length; lane++) {
        final e = entries[lane];
        fishOptions.add(
          FishOption(
            id: e.opt.id,
            label: String.fromCharCode(65 + lane),
            content: e.opt.content.trim(),
            isCorrect: e.isCorrect,
            laneIndex: lane,
            palette: palettes[lane % palettes.length],
            movingRight: lane.isEven,
            speedFactor: 0.85 + rng.nextDouble() * 0.45,
            phaseOffset: rng.nextDouble(),
          ),
        );
      }

      result.add(
        FishingQuestion(
          questionId: q.id,
          content: prompt,
          type: q.type,
          options: fishOptions,
          correctOptionIds: validCorrectIds,
          explanation: q.explanation,
        ),
      );
    }

    return result;
  }
}

/// Isolated, pure scoring engine for the Fishing Mini-Game.
abstract final class FishingScoring {
  static const int basePoints = 100;
  static const int comboStepBonus = 25;
  static const int maxComboBonus = 150;
  static const int maxSpeedBonus = 30;

  /// Computes points for a correct answer given [nextCombo] (>= 1)
  /// and [remainingTimeRatio] in [0.0, 1.0].
  static int pointsForCorrect({
    required int nextCombo,
    required double remainingTimeRatio,
  }) {
    final comboBonus = ((nextCombo - 1).clamp(0, 20) * comboStepBonus).clamp(
      0,
      maxComboBonus,
    );
    final speedBonus = (remainingTimeRatio.clamp(0.0, 1.0) * maxSpeedBonus)
        .round();
    return basePoints + comboBonus + speedBonus;
  }
}

enum FishingTurnOutcome { correct, wrong, timeout }

class FishingTurnRecord {
  const FishingTurnRecord({
    required this.question,
    required this.selectedOptionIds,
    required this.outcome,
    required this.pointsEarned,
    required this.comboAfter,
  });

  final FishingQuestion question;
  final List<int> selectedOptionIds;
  final FishingTurnOutcome outcome;
  final int pointsEarned;
  final int comboAfter;
}

class FishingGameResult {
  const FishingGameResult({
    required this.totalScore,
    required this.correctCount,
    required this.wrongCount,
    required this.timeoutCount,
    required this.maxCombo,
    required this.livesLost,
    required this.maxLives,
    required this.totalQuestions,
    required this.records,
  });

  final int totalScore;
  final int correctCount;
  final int wrongCount;
  final int timeoutCount;
  final int maxCombo;
  final int livesLost;
  final int maxLives;
  final int totalQuestions;
  final List<FishingTurnRecord> records;

  int get playedCount => records.length;

  int get accuracyPct => accuracyPercent(correctCount, playedCount);

  double get score10 => playedCount == 0
      ? 0
      : double.parse(((correctCount / playedCount) * 10).toStringAsFixed(1));

  /// Converts completed game records into a [PlayResult] so the existing
  /// [QuizReviewPage] can display full question/answer review without duplication.
  PlayResult toPlayResult(int attemptId) {
    final questions = records.map((r) {
      final q = r.question;
      return ResultQuestion(
        questionId: q.questionId,
        content: q.content,
        options: q.options
            .map((o) => PlayOption(id: o.id, content: o.content))
            .toList(),
        selectedOptionIds: r.selectedOptionIds,
        correctOptionIds: q.correctOptionIds.toList(),
        correct: r.outcome == FishingTurnOutcome.correct,
        explanation: q.explanation,
      );
    }).toList();

    return PlayResult(
      attemptId: attemptId,
      status: 'SUBMITTED',
      correctCount: correctCount,
      totalCount: questions.length,
      score: correctCount.toDouble(),
      totalScore: questions.length.toDouble(),
      score10: score10,
      questions: questions,
    );
  }
}
