package project.backend.service;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.stream.Collectors;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import lombok.RequiredArgsConstructor;
import project.backend.dto.QuizSummaryDto;
import project.backend.dto.QuizPageResponse;
import project.backend.entity.Quiz;
import project.backend.enums.QuizStatus;
import project.backend.enums.SubjectGroup;
import project.backend.repository.QuestionRepository;
import project.backend.repository.QuizRepository;

@Service
@RequiredArgsConstructor
public class QuizService {
    // Nếu đề có trên bao nhiêu lượt làm thì sẽ dán nhãn là phổ biến
    private static final int POPULAR_PLAYS = 500;

    // Mỗi lần lấy tối đa bao nhiêu đề
    private static final int MAX_PAGE_SIZE = 10;// Lấy ít vì màn hình mobile nó thế
    private final QuizRepository quizRepository;
    private final QuestionRepository questionRepository;

    @Transactional(readOnly = true)
    public QuizPageResponse search(SubjectGroup subjectGroup, String keyword, int page, int size) {
        int pageNumber = Math.max(page, 0);
        int pageSize = Math.min(Math.max(size, 1), MAX_PAGE_SIZE);
        Page<Quiz> quizzes = quizRepository.search(
                subjectGroup,
                keyword.trim(),
                PageRequest.of(pageNumber, pageSize));

        List<QuizSummaryDto> dtos = toDtoList(quizzes.getContent());
        return new QuizPageResponse(
                dtos,
                quizzes.getNumber(),
                quizzes.getSize(),
                quizzes.getTotalElements(),
                quizzes.getTotalPages());
    }

    @Transactional(readOnly = true)
    public QuizSummaryDto getPublicQuizDetails(Long id) {
        Quiz quiz = quizRepository.findPublicById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy đề"));

        return toDtoList(List.of(quiz)).get(0);
    }

    private List<QuizSummaryDto> toDtoList(List<Quiz> quizzes) {
        if (quizzes.isEmpty()) {
            return new ArrayList<>();
        }

        // Hỏi database một lần: mỗi đề có bao nhiêu câu hỏi và giúp tìm nhanh thay vì
        // phải chạy một vòng lặp
        Map<Long, Integer> questionCounts = countQuestions(quizzes);

        return quizzes.stream().map(quiz -> toDto(quiz, questionCounts)).toList();
    }

    private Map<Long, Integer> countQuestions(List<Quiz> quizzes) {
        // Gom id của các đề vào một danh sách
        List<Long> quizIds = quizzes.stream().map(Quiz::getId).toList();

        // Chuyển câu lệnh từ questionRepository sang một collect -> map
        return questionRepository.countByQuizIds(quizIds).stream()
                .collect(Collectors.toMap(row -> (Long) row[0], row -> ((Number) row[1]).intValue()));
    }

    private QuizSummaryDto toDto(Quiz quiz, Map<Long, Integer> questionCounts) {
        int plays = Optional.ofNullable(quiz.getPlayCount()).orElse(0);
        int duration = Optional.ofNullable(quiz.getDurationMinutes()).orElse(0);
        double rating = Optional.ofNullable(quiz.getRatingAvg()).orElse(0.0);
        int ratingCount = Optional.ofNullable(quiz.getRatingCount()).orElse(0);

        // Không có trong bảng tra nghĩa là đề chưa có câu hỏi nào
        int questionCount = questionCounts.getOrDefault(quiz.getId(), 0);

        boolean popular = plays >= POPULAR_PLAYS;

        return new QuizSummaryDto(
                quiz.getId(),
                quiz.getTitle(),
                quiz.getSubject().getName(),
                quiz.getSubject().getLevel().getName(),
                questionCount,
                duration,
                rating,
                ratingCount,
                plays,
                popular,
                quiz.getQuizVisibility().name(),
                quiz.getQuizStatus().name());
    }
}
