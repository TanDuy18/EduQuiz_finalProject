import 'quiz_play_repository.dart';

enum QuestionKind { singleChoice, multipleChoice, trueFalse }

enum PerformanceTone { success, info, warning, danger }

class ResultPerformance {
  const ResultPerformance({
    required this.levelLabel,
    required this.headline,
    required this.feedback,
    required this.tone,
  });

  final String levelLabel;
  final String headline;
  final String feedback;
  final PerformanceTone tone;
}

/// Exact set comparison for SINGLE_CHOICE, MULTIPLE_CHOICE, and TRUE_FALSE.
/// MULTIPLE_CHOICE requires selecting ALL correct options and ZERO wrong options.
bool isAnswerSetCorrect(
  Iterable<int> selectedOptionIds,
  Iterable<int> correctOptionIds,
) {
  final selected = selectedOptionIds.toSet();
  final correct = correctOptionIds.toSet();
  if (selected.isEmpty || correct.isEmpty) return false;
  return selected.length == correct.length && selected.containsAll(correct);
}

/// Evaluates a ResultQuestion faithfully:
/// - Unanswered if selectedOptionIds is empty.
/// - For MULTIPLE_CHOICE (or when Backend `correct` is null), checks exact Set equality.
/// - When Backend returns `correct` and it matches set equality (or SINGLE/TRUE_FALSE), uses exact verification.
bool evaluateQuestionCorrect(ResultQuestion q) {
  if (q.selectedOptionIds.isEmpty) return false;
  if (q.correctOptionIds.isNotEmpty) {
    return isAnswerSetCorrect(q.selectedOptionIds, q.correctOptionIds);
  }
  return q.correct == true;
}

QuestionKind inferQuestionKind(
  ResultQuestion q, {
  String? explicitType,
}) {
  if (explicitType != null) {
    switch (explicitType.toUpperCase()) {
      case 'MULTIPLE_CHOICE':
        return QuestionKind.multipleChoice;
      case 'TRUE_FALSE':
        return QuestionKind.trueFalse;
      case 'SINGLE_CHOICE':
        return QuestionKind.singleChoice;
    }
  }
  if (q.correctOptionIds.length > 1 || q.selectedOptionIds.length > 1) {
    return QuestionKind.multipleChoice;
  }
  if (q.options.length == 2) {
    final labels = q.options.map((o) => o.content.trim().toLowerCase()).toSet();
    if ((labels.contains('đúng') && labels.contains('sai')) ||
        (labels.contains('true') && labels.contains('false'))) {
      return QuestionKind.trueFalse;
    }
  }
  return QuestionKind.singleChoice;
}

String questionKindLabel(QuestionKind kind) => switch (kind) {
  QuestionKind.singleChoice => 'Một đáp án',
  QuestionKind.multipleChoice => 'Nhiều đáp án',
  QuestionKind.trueFalse => 'Đúng / Sai',
};

int accuracyPercent(int correctCount, int totalCount) {
  if (totalCount <= 0) return 0;
  return ((correctCount / totalCount) * 100).round().clamp(0, 100);
}

String formatDurationVi(Duration? duration) {
  if (duration == null || duration.isNegative) return 'Chưa ghi nhận';
  final totalSeconds = duration.inSeconds;
  if (totalSeconds < 60) return '$totalSeconds giây';
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours giờ $minutes phút';
  }
  return seconds > 0 ? '$minutes phút $seconds giây' : '$minutes phút';
}

String formatDateTimeVi(DateTime? dt) {
  if (dt == null) return 'Chưa ghi nhận';
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final y = local.year;
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$d/$m/$y · $h:$min';
}

ResultPerformance evaluateResultPerformance({
  required double score10,
  required int accuracyPct,
  required int wrongCount,
  required int unansweredCount,
}) {
  if (score10 >= 8.5) {
    return ResultPerformance(
      levelLabel: 'Xuất sắc',
      headline: 'Kết quả rất ấn tượng!',
      feedback: wrongCount == 0 && unansweredCount == 0
          ? 'Bạn trả lời chính xác toàn bộ câu hỏi trong bài thi này.'
          : 'Độ chính xác đạt $accuracyPct%. Xem nhanh ${wrongCount + unansweredCount} câu chưa trọn điểm để đạt mức hoàn hảo.',
      tone: PerformanceTone.success,
    );
  }
  if (score10 >= 7.0) {
    return ResultPerformance(
      levelLabel: 'Khá giỏi',
      headline: 'Nền tảng kiến thức vững vàng',
      feedback: unansweredCount > 0
          ? 'Bạn đạt $accuracyPct% câu đúng nhưng còn bỏ trống $unansweredCount câu. Phân bổ thời gian hợp lý hơn sẽ giúp điểm cao hơn.'
          : 'Bạn làm đúng $accuracyPct% số câu. Xem lại giải thích ở $wrongCount câu sai để củng cố kiến thức.',
      tone: PerformanceTone.info,
    );
  }
  if (score10 >= 5.0) {
    return ResultPerformance(
      levelLabel: 'Đạt yêu cầu',
      headline: 'Hoàn thành mức cơ bản',
      feedback: unansweredCount > 0
          ? 'Còn $wrongCount câu sai và $unansweredCount câu bỏ trống. Hãy xem lại đáp án đúng và luyện lại đề này.'
          : 'Bạn còn nhầm lẫn ở $wrongCount câu hỏi. Xem lại phần giải thích từng câu để cải thiện kết quả.',
      tone: PerformanceTone.warning,
    );
  }
  return ResultPerformance(
    levelLabel: 'Cần ôn tập thêm',
    headline: 'Cần củng cố kiến thức nền',
    feedback: unansweredCount > 0
        ? 'Độ chính xác $accuracyPct% và còn $unansweredCount câu bỏ trống. Hãy xem lại đáp án chi tiết rồi thử làm lại.'
        : 'Độ chính xác hiện tại là $accuracyPct%. Hãy đọc kỹ đáp án đúng và giải thích ở mục Xem lại đáp án.',
    tone: PerformanceTone.danger,
  );
}
