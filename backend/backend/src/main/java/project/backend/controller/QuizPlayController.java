package project.backend.controller;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import lombok.RequiredArgsConstructor;
import project.backend.dto.PlayDto.AttemptDto;
import project.backend.dto.PlayDto.CreateAttemptRequest;
import project.backend.dto.PlayDto.ReportRequest;
import project.backend.dto.PlayDto.ResultDto;
import project.backend.dto.PlayDto.SaveAnswersRequest;
import project.backend.dto.PlayDto.SubmitRequest;
import project.backend.service.QuizPlayService;

/**
 * Nếu các controller khác của bạn KHÔNG có tiền tố /api/v1 (vì đã đặt context-path),
 * hãy đổi @RequestMapping("/api/v1") thành @RequestMapping.
 */
@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class QuizPlayController {

    private final QuizPlayService service;

    /** Lấy id người dùng từ token. Sửa cho khớp cách JwtFilter của bạn gắn principal. */
    private static Long uid(Authentication auth) {
        return Long.valueOf(auth.getName()); // giả định: name = userId
    }

    /** Bắt đầu (hoặc làm tiếp) một lượt làm bài. Trả về câu hỏi theo chế độ. */
    @PostMapping("/quizzes/{quizId}/attempts")
    public AttemptDto start(Authentication auth, @PathVariable Long quizId,
            @RequestBody(required = false) CreateAttemptRequest body) {
        return service.start(uid(auth), quizId, body);
    }

    /** Lưu đáp án đã chọn (tự lưu, hoặc "Lưu quá trình và thoát"). */
    @PutMapping("/attempts/{attemptId}/answers")
    public ResponseEntity<Void> save(Authentication auth, @PathVariable Long attemptId,
            @RequestBody SaveAnswersRequest body) {
        service.saveAnswers(uid(auth), attemptId, body.answers());
        return ResponseEntity.noContent().build();
    }

    /** Nộp bài: có thể kèm đáp án cuối cùng. Trả về điểm và đáp án đúng. */
    @PostMapping("/attempts/{attemptId}/submit")
    public ResultDto submit(Authentication auth, @PathVariable Long attemptId,
            @RequestBody(required = false) SubmitRequest body) {
        return service.submit(uid(auth), attemptId, body == null ? null : body.answers());
    }

    /** Xem lại kết quả của lượt đã nộp. */
    @GetMapping("/attempts/{attemptId}/result")
    public ResultDto result(Authentication auth, @PathVariable Long attemptId) {
        return service.result(uid(auth), attemptId);
    }

    /** Báo lỗi một câu hỏi. */
    @PostMapping("/quizzes/{quizId}/questions/{questionId}/reports")
    public ResponseEntity<Void> report(Authentication auth, @PathVariable Long quizId,
            @PathVariable Long questionId, @RequestBody ReportRequest body) {
        service.report(uid(auth), quizId, questionId, body);
        return ResponseEntity.noContent().build();
    }
}
