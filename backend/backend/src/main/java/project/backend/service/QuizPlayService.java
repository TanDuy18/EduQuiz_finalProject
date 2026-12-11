package project.backend.service;

import java.time.LocalDateTime;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.util.stream.IntStream;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import lombok.RequiredArgsConstructor;
import project.backend.dto.PlayDto.AnswerItem;
import project.backend.dto.PlayDto.AttemptDto;
import project.backend.dto.PlayDto.CreateAttemptRequest;
import project.backend.dto.PlayDto.OptionDto;
import project.backend.dto.PlayDto.QuestionDto;
import project.backend.dto.PlayDto.ReportRequest;
import project.backend.dto.PlayDto.ResultDto;
import project.backend.dto.PlayDto.ResultQuestionDto;
import project.backend.entity.AttemptAnswer;
import project.backend.entity.Question;
import project.backend.entity.QuestionOption;
import project.backend.entity.QuestionReport;
import project.backend.entity.Quiz;
import project.backend.entity.QuizAttempt;
import project.backend.enums.AttemptStatus;
import project.backend.enums.QuestionType;
import project.backend.enums.QuizMode;
import project.backend.enums.QuizStatus;
import project.backend.enums.QuizVisibility;
import project.backend.repository.QuestionReportRepository;
import project.backend.repository.QuestionRepository;
import project.backend.repository.QuizAttemptRepository;
// Hai repository này bạn đã có (dùng cho /quizzes), nếu tên/package khác thì sửa import:
import project.backend.repository.QuizRepository;
import project.backend.repository.UserRepository;

/**
 * Luồng làm bài: tạo lượt làm -> lưu đáp án -> nộp -> xem kết quả (+ báo lỗi
 * câu hỏi).
 * Chế độ (PRACTICE / MOD_EXAM) được ghi vào QuizAttempt ngay lúc tạo, nên
 * server luôn biết lượt này có được gửi đáp án hay không, app không đổi giữa
 * chừng được.
 */
@Service
@RequiredArgsConstructor
public class QuizPlayService {

    private static final int GRACE_SECONDS = 10; // du di mạng khi nộp sát giờ

    private final QuizRepository quizRepo;
    private final UserRepository userRepo;
    private final QuestionRepository questionRepo;
    private final QuizAttemptRepository attemptRepo;
    private final QuestionReportRepository reportRepo;

    // ============================ 1. Tạo / làm tiếp lượt làm
    // ============================
    @Transactional
    public AttemptDto start(Long userId, Long quizId, CreateAttemptRequest req) {
        Quiz quiz = quizRepo.findById(quizId).orElseThrow(() -> notFound("Không tìm thấy đề"));

        checkCanPlay(quiz, userId, req == null ? null : req.accessCode());

        QuizMode mode = (req == null || req.mode() == null) ? QuizMode.MOD_EXAM : req.mode();
        boolean forceNew = req != null && req.forceNew().equals(true);
        var existing = attemptRepo.findFirstByUser_IdAndQuiz_IdAndModeAndStatusOrderByStartedAtDesc(
                userId, quizId, mode, AttemptStatus.IN_PROGRESS);
        if (existing.isPresent()) {
            QuizAttempt old = existing.get();

            if (forceNew) { // Nếu người dùng yêu cầu một một lượt làm mới

            } else {
                if (!isExpired(old)) return toDto(old, true); 
                finish(old, AttemptStatus.EXPIRED);
            }
        }

        List<Question> questions = questionRepo.findAllWithOptions(quizId);
        if (questions.isEmpty())
            throw bad("Đề này chưa có câu hỏi");

        QuizAttempt a = new QuizAttempt();
        a.setUser(userRepo.getReferenceById(userId));
        a.setQuiz(quiz);
        a.setMode(mode);
        a.setTotalCount(questions.size());
        a.setTotalScore(questions.stream().mapToDouble(Question::getScore).sum());

        if (mode == QuizMode.MOD_EXAM) {
            int full = quiz.getDurationMinutes() == null ? 45 : quiz.getDurationMinutes();
            int minutes = (req == null || req.minutes() == null)
                    ? full
                    : Math.max(1, Math.min(req.minutes(), full)); // không được vượt giờ của đề
            a.setDurationMinutes(minutes);
            a.setExpiresAt(a.getStartedAt().plusMinutes(minutes));
        }

        int order = 0;
        for (Question q : questions) {
            AttemptAnswer aa = new AttemptAnswer();
            aa.setQuestion(q);
            aa.setUser(a.getUser());
            aa.setOrderIndex(order++);
            a.addAnswer(aa);
        }
        attemptRepo.save(a);
        return toDto(a, false);
    }

    private void checkCanPlay(Quiz quiz, Long userId, String accessCode) {
        boolean owner = quiz.getUser().getId().equals(userId);
        if (owner)
            return;
        if (quiz.getQuizStatus() != QuizStatus.PUBLISHED || quiz.getQuizVisibility() == QuizVisibility.PRIVATE) {
            throw notFound("Không tìm thấy đề");
        }
        if (quiz.getQuizVisibility() == QuizVisibility.ASSIGNED
                && (quiz.getAccessCode() == null || !quiz.getAccessCode().equals(accessCode))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Cần mã truy cập để làm đề này");
        }
    }

    // ============================ 2. Lưu đáp án (tự lưu / lưu quá trình)
    // ============================

    @Transactional
    public void saveAnswers(Long userId, Long attemptId, List<AnswerItem> items) {
        QuizAttempt a = load(userId, attemptId);
        if (a.getStatus() != AttemptStatus.IN_PROGRESS)
            throw conflict("Bài đã được nộp");
        if (isExpired(a))
            throw conflict("Đã hết giờ, hãy nộp bài");
        applyAnswers(a, items);
    }

    private void applyAnswers(QuizAttempt a, List<AnswerItem> items) {
        if (items == null)
            return;
        Map<Long, AttemptAnswer> byQuestion = a.getAnswers().stream()
                .collect(Collectors.toMap(x -> x.getQuestion().getId(), Function.identity()));

        for (AnswerItem it : items) {
            AttemptAnswer aa = byQuestion.get(it.questionId());
            if (aa == null)
                throw bad("Câu hỏi không thuộc lượt làm này: " + it.questionId());

            Question q = aa.getQuestion();
            Map<Long, QuestionOption> options = q.getOptions().stream()
                    .collect(Collectors.toMap(QuestionOption::getId, Function.identity()));

            Set<QuestionOption> chosen = new HashSet<>();
            if (it.optionIds() != null) {
                for (Long id : it.optionIds()) {
                    QuestionOption o = options.get(id);
                    if (o == null)
                        throw bad("Đáp án không thuộc câu hỏi " + q.getId());
                    chosen.add(o);
                }
            }
            if (q.getType() != QuestionType.MULTIPLE_CHOICE && chosen.size() > 1) {
                throw bad("Câu " + q.getId() + " chỉ được chọn một đáp án");
            }
            aa.select(chosen);
        }
    }

    // ============================ 3. Nộp bài + kết quả
    // ============================

    @Transactional
    public ResultDto submit(Long userId, Long attemptId, List<AnswerItem> items) {
        QuizAttempt a = load(userId, attemptId);
        if (a.getStatus() == AttemptStatus.IN_PROGRESS) {
            boolean expired = isExpired(a);
            if (!expired)
                applyAnswers(a, items); // quá giờ thì chỉ chấm phần đã lưu
            finish(a, expired ? AttemptStatus.EXPIRED : AttemptStatus.SUBMITTED);
        }
        return toResult(a);
    }

    @Transactional(readOnly = true)
    public ResultDto result(Long userId, Long attemptId) {
        QuizAttempt a = load(userId, attemptId);
        if (a.getStatus() == AttemptStatus.IN_PROGRESS)
            throw conflict("Bài chưa nộp");
        return toResult(a);
    }

    /**
     * Chấm điểm: câu đúng khi chọn ĐỦ và ĐÚNG tập đáp án (câu nhiều đáp án không
     * chấm nửa đúng).
     */
    private void finish(QuizAttempt a, AttemptStatus status) {
        int ok = 0;
        double score = 0;
        for (AttemptAnswer aa : a.getAnswers()) {
            Question q = aa.getQuestion();
            Set<Long> right = q.getOptions().stream()
                    .filter(QuestionOption::isCorrect).map(QuestionOption::getId).collect(Collectors.toSet());
            Set<Long> picked = aa.getSelectedOptions().stream()
                    .map(QuestionOption::getId).collect(Collectors.toSet());
            boolean good = aa.isAnswered() && !right.isEmpty() && picked.equals(right);
            aa.setCorrect(good);
            aa.setEarnedScore(good ? q.getScore() : 0.0);
            if (good) {
                ok++;
                score += q.getScore();
            }
        }
        a.setCorrectCount(ok);
        a.setScore(score);
        a.setStatus(status);
        a.setSubmittedAt(LocalDateTime.now());

        Quiz quiz = a.getQuiz();
        quiz.setPlayCount((quiz.getPlayCount() == null ? 0 : quiz.getPlayCount()) + 1);
    }

    // ============================ 4. Báo lỗi câu hỏi ============================

    @Transactional
    public void report(Long userId, Long quizId, Long questionId, ReportRequest req) {
        if (req == null || req.reason() == null || req.reason().isBlank())
            throw bad("Thiếu lý do báo lỗi");
        Question q = questionRepo.findById(questionId).orElseThrow(() -> notFound("Không tìm thấy câu hỏi"));
        if (!q.getQuiz().getId().equals(quizId))
            throw bad("Câu hỏi không thuộc đề này");
        // Đã báo mà chưa xử lý thì không tạo trùng
        if (reportRepo.existsByQuestion_IdAndUser_IdAndStatus(questionId, userId, "OPEN"))
            return;

        QuestionReport r = new QuestionReport();
        r.setQuestion(q);
        r.setUser(userRepo.getReferenceById(userId));
        r.setReason(req.reason().trim().substring(0, Math.min(100, req.reason().trim().length())));
        r.setNote(req.note() == null ? null : req.note().substring(0, Math.min(1000, req.note().length())));
        reportRepo.save(r);
    }

    // ============================ Chuyển sang DTO ============================

    private AttemptDto toDto(QuizAttempt a, boolean resumed) {
        boolean practice = a.getMode() == QuizMode.PRACTICE;
        List<QuestionDto> qs = sorted(a).stream().map(aa -> questionDto(aa, practice)).toList();
        return new AttemptDto(a.getId(), a.getMode(), a.getExpiresAt(), resumed, qs);
    }

    private QuestionDto questionDto(AttemptAnswer aa, boolean practice) {
        Question q = aa.getQuestion();
        List<QuestionOption> opts = q.getOptions();
        List<Long> selected = aa.getSelectedOptions().stream().map(QuestionOption::getId).sorted().toList();

        // Chỉ luyện tập mới được biết đáp án đúng. Thi thử: null -> không có trong
        // JSON.
        List<Integer> correct = practice
                ? IntStream.range(0, opts.size()).filter(i -> opts.get(i).isCorrect()).boxed().toList()
                : null;

        return new QuestionDto(
                q.getId(),
                q.getContent(),
                q.getType(),
                q.getType() == QuestionType.MULTIPLE_CHOICE,
                toOptionDtos(opts),
                selected,
                correct,
                practice ? q.getExplanation() : null);
    }

    private ResultDto toResult(QuizAttempt a) {
        List<ResultQuestionDto> qs = sorted(a).stream().map(aa -> {
            Question q = aa.getQuestion();
            return new ResultQuestionDto(
                    q.getId(),
                    q.getContent(),
                    toOptionDtos(q.getOptions()),
                    aa.getSelectedOptions().stream().map(QuestionOption::getId).sorted().toList(),
                    q.getOptions().stream().filter(QuestionOption::isCorrect).map(QuestionOption::getId).toList(),
                    aa.getCorrect(),
                    q.getExplanation());
        }).toList();

        double score = a.getScore() == null ? 0 : a.getScore();
        double total = a.getTotalScore() == null ? 0 : a.getTotalScore();
        double score10 = total == 0 ? 0 : Math.round(score / total * 100.0) / 10.0;
        return new ResultDto(a.getId(), a.getStatus(),
                a.getCorrectCount() == null ? 0 : a.getCorrectCount(),
                a.getTotalCount() == null ? 0 : a.getTotalCount(),
                score, total, score10, qs);
    }

    private List<OptionDto> toOptionDtos(List<QuestionOption> opts) {
        return opts.stream().map(o -> new OptionDto(o.getId(), o.getContent())).toList();
    }

    private List<AttemptAnswer> sorted(QuizAttempt a) {
        return a.getAnswers().stream().sorted(Comparator.comparing(AttemptAnswer::getOrderIndex)).toList();
    }

    // ============================ Tiện ích ============================

    private QuizAttempt load(Long userId, Long attemptId) {
        return attemptRepo.findByIdAndUser_Id(attemptId, userId)
                .orElseThrow(() -> notFound("Không tìm thấy lượt làm bài"));
    }

    private boolean isExpired(QuizAttempt a) {
        return a.getExpiresAt() != null && LocalDateTime.now().isAfter(a.getExpiresAt().plusSeconds(GRACE_SECONDS));
    }

    private static ResponseStatusException notFound(String m) {
        return new ResponseStatusException(HttpStatus.NOT_FOUND, m);
    }

    private static ResponseStatusException bad(String m) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, m);
    }

    private static ResponseStatusException conflict(String m) {
        return new ResponseStatusException(HttpStatus.CONFLICT, m);
    }
}
