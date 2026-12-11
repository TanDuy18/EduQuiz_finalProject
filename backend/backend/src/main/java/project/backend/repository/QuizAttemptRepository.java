package project.backend.repository;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;

import project.backend.entity.QuizAttempt;
import project.backend.enums.AttemptStatus;
import project.backend.enums.QuizMode;

public interface QuizAttemptRepository extends JpaRepository<QuizAttempt, Long> {

    @EntityGraph(attributePaths = "quiz")
    List<QuizAttempt> findByUser_IdAndStatusOrderByStartedAtDesc(Long userId, AttemptStatus status);

    Optional<QuizAttempt> findByIdAndUser_Id(Long id, Long userId);

    /** Lượt đang làm dở cùng đề + cùng chế độ, để "làm tiếp". */
    Optional<QuizAttempt> findFirstByUser_IdAndQuiz_IdAndModeAndStatusOrderByStartedAtDesc(
            Long userId, Long quizId, QuizMode mode, AttemptStatus status);
}
