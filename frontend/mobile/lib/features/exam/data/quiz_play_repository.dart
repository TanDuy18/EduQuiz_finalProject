import 'package:dio/dio.dart';
import 'package:eduquiz/core/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ============== MODELS ==============

class PlayOption {
  const PlayOption({required this.id, required this.content});
  final int id;
  final String content;

  factory PlayOption.fromJson(Map<String, dynamic> j) => PlayOption(
        id: (j['id'] as num).toInt(),
        content: j['content'] as String,
      );
}

class PlayQuestion {
  const PlayQuestion({
    required this.id,
    required this.content,
    required this.type,
    required this.multiple,
    required this.options,
    required this.selectedOptionIds,
    this.correctIndexes,
    this.explanation,
  });

  final int id;
  final String content;
  final String type;
  final bool multiple;
  final List<PlayOption> options;
  final Set<int> selectedOptionIds;
  /// null = MOD_EXAM (không lộ đáp án); có giá trị = PRACTICE
  final List<int>? correctIndexes;
  final String? explanation;

  factory PlayQuestion.fromJson(Map<String, dynamic> j) => PlayQuestion(
        id: (j['id'] as num).toInt(),
        content: j['content'] as String,
        type: j['type'] as String,
        multiple: j['multiple'] as bool,
        options: (j['options'] as List)
            .map((o) => PlayOption.fromJson(o as Map<String, dynamic>))
            .toList(),
        selectedOptionIds: ((j['selectedOptionIds'] as List?) ?? [])
            .map((e) => (e as num).toInt())
            .toSet(),
        correctIndexes: (j['correctIndexes'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList(),
        explanation: j['explanation'] as String?,
      );
}

class PlayAttempt {
  const PlayAttempt({
    required this.attemptId,
    required this.mode,
    this.expiresAt,
    required this.resumed,
    required this.questions,
  });

  final int attemptId;
  final String mode; // PRACTICE / MOD_EXAM / ASSIGNED
  final DateTime? expiresAt; // null = PRACTICE
  final bool resumed;
  final List<PlayQuestion> questions;

  factory PlayAttempt.fromJson(Map<String, dynamic> j) => PlayAttempt(
        attemptId: (j['attemptId'] as num).toInt(),
        mode: j['mode'] as String,
        expiresAt: j['expiresAt'] != null
            ? DateTime.parse(j['expiresAt'] as String)
            : null,
        resumed: j['resumed'] as bool? ?? false,
        questions: (j['questions'] as List)
            .map((q) => PlayQuestion.fromJson(q as Map<String, dynamic>))
            .toList(),
      );
}

class AnswerItem {
  const AnswerItem({required this.questionId, required this.optionIds});
  final int questionId;
  final List<int> optionIds;

  Map<String, dynamic> toJson() =>
      {'questionId': questionId, 'optionIds': optionIds};
}

class ResultQuestion {
  const ResultQuestion({
    required this.questionId,
    required this.content,
    required this.options,
    required this.selectedOptionIds,
    required this.correctOptionIds,
    this.correct,
    this.explanation,
  });

  final int questionId;
  final String content;
  final List<PlayOption> options;
  final List<int> selectedOptionIds;
  final List<int> correctOptionIds;
  final bool? correct;
  final String? explanation;

  factory ResultQuestion.fromJson(Map<String, dynamic> j) => ResultQuestion(
        questionId: (j['questionId'] as num).toInt(),
        content: j['content'] as String,
        options: (j['options'] as List)
            .map((o) => PlayOption.fromJson(o as Map<String, dynamic>))
            .toList(),
        selectedOptionIds: ((j['selectedOptionIds'] as List?) ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        correctOptionIds: ((j['correctOptionIds'] as List?) ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        correct: j['correct'] as bool?,
        explanation: j['explanation'] as String?,
      );
}

class PlayResult {
  const PlayResult({
    required this.attemptId,
    required this.status,
    required this.correctCount,
    required this.totalCount,
    required this.score,
    required this.totalScore,
    required this.score10,
    required this.questions,
  });

  final int attemptId;
  final String status;
  final int correctCount;
  final int totalCount;
  final double score;
  final double totalScore;
  final double score10;
  final List<ResultQuestion> questions;

  factory PlayResult.fromJson(Map<String, dynamic> j) => PlayResult(
        attemptId: (j['attemptId'] as num).toInt(),
        status: j['status'] as String,
        correctCount: (j['correctCount'] as num).toInt(),
        totalCount: (j['totalCount'] as num).toInt(),
        score: (j['score'] as num).toDouble(),
        totalScore: (j['totalScore'] as num).toDouble(),
        score10: (j['score10'] as num).toDouble(),
        questions: (j['questions'] as List)
            .map((q) => ResultQuestion.fromJson(q as Map<String, dynamic>))
            .toList(),
      );
}

// ============== ENUM ==============

enum QuizModeApi {
  practice,
  modExam,
  assigned;

  String get apiValue => switch (this) {
        practice => 'PRACTICE',
        modExam => 'MOD_EXAM',
        assigned => 'ASSIGNED',
      };
}

// ============== REPOSITORY ==============

class QuizPlayRepository {
  QuizPlayRepository(this._dio);
  final Dio _dio;

  /// Bắt đầu (hoặc resume) một attempt. Trả câu hỏi + expiresAt.
  Future<PlayAttempt> start(
    int quizId, {
    required QuizModeApi mode,
    int? minutes,
    String? accessCode,
    bool forceNew = false,
  }) async {
    final res = await _dio.post(
      '/quizzes/$quizId/attempts',
      data: {
        'mode': mode.apiValue,
        if (minutes != null) 'minutes': minutes,
        if (accessCode != null && accessCode.isNotEmpty) 'accessCode': accessCode,
        'forceNew': forceNew,
      },
    );
    return PlayAttempt.fromJson(res.data as Map<String, dynamic>);
  }

  /// Lưu tạm đáp án (auto-save hoặc "Lưu và thoát").
  Future<void> saveAnswers(int attemptId, List<AnswerItem> answers) async {
    await _dio.put(
      '/attempts/$attemptId/answers',
      data: {'answers': answers.map((a) => a.toJson()).toList()},
    );
  }

  /// Nộp bài + chấm điểm.
  Future<PlayResult> submit(int attemptId, List<AnswerItem> answers) async {
    final res = await _dio.post(
      '/attempts/$attemptId/submit',
      data: {'answers': answers.map((a) => a.toJson()).toList()},
    );
    return PlayResult.fromJson(res.data as Map<String, dynamic>);
  }

  /// Xem lại kết quả (không nộp).
  Future<PlayResult> result(int attemptId) async {
    final res = await _dio.get('/attempts/$attemptId/result');
    return PlayResult.fromJson(res.data as Map<String, dynamic>);
  }

  /// Báo lỗi câu hỏi.
  Future<void> report(
    int quizId,
    int questionId,
    String reason,
    String? note,
  ) async {
    await _dio.post(
      '/quizzes/$quizId/questions/$questionId/reports',
      data: {'reason': reason, 'note': note},
    );
  }
}

final quizPlayRepositoryProvider = Provider(
  (ref) => QuizPlayRepository(ref.watch(dioProvider)),
);
