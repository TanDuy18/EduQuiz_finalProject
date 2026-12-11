package project.backend.dto;

import java.time.LocalDateTime;
import java.util.List;

import project.backend.enums.AttemptStatus;
import project.backend.enums.QuestionType;
import project.backend.enums.QuizMode;

public final class PlayDto {
    private PlayDto() {
    };

    // Request
    public record CreateAttemptRequest(QuizMode mode, Integer minutes, String accessCode, Boolean forceNew) {
    }

    public record AnswerItem(Long questionId, List<Long> optionIds) {
    }

    public record SaveAnswersRequest(List<AnswerItem> answers) {
    }

    public record SubmitRequest(List<AnswerItem> answers) {
    }

    public record ReportRequest(String reason, String note) {
    }

    public record OptionDto(Long id, String content) {
    }

    public record QuestionDto(
            Long id,
            String content,
            QuestionType type,
            boolean multiple,
            List<OptionDto> options,
            List<Long> selectedOptionIds, // để làm tiếp bài đang dở
            List<Integer> correctIndexes, // 0 = đáp án đầu tiên
            String explanation) {
    }

    public record AttemptDto(
            Long attemptId,
            QuizMode mode,
            LocalDateTime expiresAt, // null nếu PRACTICE
            boolean resumed, // true = đang làm tiếp lượt cũ
            List<QuestionDto> questions) {
    }

    // ---------- Kết quả sau khi nộp ----------
    public record ResultQuestionDto(
            Long questionId,
            String content,
            List<OptionDto> options,
            List<Long> selectedOptionIds,
            List<Long> correctOptionIds,
            Boolean correct,
            String explanation) {
    }

    public record ResultDto(
            Long attemptId,
            AttemptStatus status,
            int correctCount,
            int totalCount,
            double score,
            double totalScore,
            double score10, // quy về thang 10, làm tròn 1 chữ số
            List<ResultQuestionDto> questions) {
    }
}
