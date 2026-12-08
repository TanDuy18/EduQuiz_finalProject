package project.backend.repository;

import java.util.Optional;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import project.backend.entity.Quiz;
import project.backend.enums.SubjectGroup;

public interface QuizRepository extends JpaRepository<Quiz, Long> {

    // LOWER thành từ thường -0- Concat nối các chuỗi lại với nhau
    // JOIN là lazy là có kết nối nhưng mà chưa lấy và JOIN FETCH là lấy luôn 
    @Query(value = """
                SELECT q from Quiz q
                JOIN FETCH q.subject s
                JOIN FETCH s.level

                WHERE q.quizStatus = project.backend.enums.QuizStatus.PUBLISHED
                AND q.quizVisibility = project.backend.enums.QuizVisibility.PUBLIC
                AND (:subject IS NULL OR s.subjectGroup = :subject)
                AND (:keyword = '' OR LOWER(q.title) LIKE LOWER(CONCAT('%', :keyword, '%')))
                ORDER BY q.playCount DESC, q.id DESC
            """, countQuery = """
            SELECT count(q) from Quiz q
            JOIN q.subject s
            WHERE q.quizStatus = project.backend.enums.QuizStatus.PUBLISHED
              AND q.quizVisibility = project.backend.enums.QuizVisibility.PUBLIC
              AND (:subject IS NULL OR s.subjectGroup = :subject)
              AND (:keyword = '' or lower(q.title) like lower(concat('%', :keyword, '%')))
            """)
    Page<Quiz> search(@Param("subject") SubjectGroup subjectGroup,
            @Param("keyword") String keyword, Pageable pageable);

    @Query("""
                SELECT q from Quiz q
                JOIN FETCH q.subject s
                JOIN FETCH s.level

                WHERE q.id = :id
                AND q.quizStatus = project.backend.enums.QuizStatus.PUBLISHED
                AND q.quizVisibility = project.backend.enums.QuizVisibility.PUBLIC 
    """)
    Optional<Quiz> findPublicById(@Param("id") Long id);

}
