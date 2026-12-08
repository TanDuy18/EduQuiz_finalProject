package project.backend.repository;

import java.util.List;
import java.util.Objects;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import project.backend.entity.Question;

@Repository
public interface QuestionRepository extends JpaRepository<Question, Long> {

    /** Trả về các dòng [quizId, số câu] cho danh sách đề. */
    @Query("select q.quiz.id, count(q) from Question q where q.quiz.id in :ids group by q.quiz.id")
    List<Object[]> countByQuizIds(@Param("ids") List<Long> ids);

}
