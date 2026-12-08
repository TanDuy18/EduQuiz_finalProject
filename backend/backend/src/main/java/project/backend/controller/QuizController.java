package project.backend.controller;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import lombok.RequiredArgsConstructor;
import project.backend.dto.QuizPageResponse;
import project.backend.dto.QuizSummaryDto;
import project.backend.enums.SubjectGroup;
import project.backend.service.QuizService;

@RestController
@RequestMapping("api/v1/quizzes")
@RequiredArgsConstructor
public class QuizController {
    private final QuizService quizService;

    @GetMapping
    public QuizPageResponse list(
            @RequestParam(required = false) SubjectGroup subject,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size) {
        return quizService.search(subject, q, page, size);
    }

    @GetMapping("/{id}")
    public QuizSummaryDto detail(@PathVariable Long id) { //Để lấy biến trên chính URL
        return quizService.getPublicQuizDetails(id);
    }
}
