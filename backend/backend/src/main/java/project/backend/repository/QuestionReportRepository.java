package project.backend.repository;

import org.springframework.data.jpa.repository.JpaRepository;

import project.backend.entity.QuestionReport;

public interface QuestionReportRepository extends JpaRepository<QuestionReport, Long> {
    boolean existsByQuestion_IdAndUser_IdAndStatus(Long questionId, Long userId, String status);
}
