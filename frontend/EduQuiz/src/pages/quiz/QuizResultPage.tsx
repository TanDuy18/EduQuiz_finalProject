import { motion, useReducedMotion } from "framer-motion";
import {
  AlertCircle,
  Award,
  BookOpen,
  CalendarClock,
  CheckCircle2,
  ClipboardList,
  Clock,
  ExternalLink,
  HelpCircle,
  Home,
  RefreshCw,
  RotateCcw,
  Share2,
  XCircle,
} from "lucide-react";
import { useEffect, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import ReviewQuestionList from "../../components/quiz/ReviewQuestionList";
import { useUI } from "../../context/UIContext";
import { attemptService } from "../../services/attemptService";
import type { AttemptResultDto } from "../../types/attempt";
import {
  computeAccuracyPercent,
  computeCompletionSeconds,
  evaluatePerformance,
  formatDateTimeVi,
  formatDurationVi,
} from "../../utils/quizGrading";

function useCountUp(target: number, durationMs = 750, decimals = 1): string {
  const prefersReduced = useReducedMotion();
  const [display, setDisplay] = useState(() => (prefersReduced ? target : 0));

  useEffect(() => {
    if (prefersReduced) {
      return;
    }
    let frameId = 0;
    const start = performance.now();
    const tick = (now: number) => {
      const elapsed = now - start;
      const t = Math.min(1, elapsed / durationMs);
      const eased = 1 - Math.pow(1 - t, 3);
      setDisplay(target * eased);
      if (t < 1) {
        frameId = requestAnimationFrame(tick);
      } else {
        setDisplay(target);
      }
    };
    frameId = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frameId);
  }, [target, durationMs, prefersReduced]);

  const finalVal = prefersReduced ? target : display;
  return decimals > 0 ? finalVal.toFixed(decimals) : String(Math.round(finalVal));
}

function ScoreProgressRing({
  score,
  accuracyPct,
  strokeColor,
}: {
  score: number;
  accuracyPct: number;
  strokeColor: string;
}) {
  const prefersReduced = useReducedMotion();
  const animatedScore = useCountUp(score, 780, 1);
  const size = 176;
  const strokeWidth = 12;
  const radius = (size - strokeWidth) / 2;
  const circumference = 2 * Math.PI * radius;
  const pct = Math.min(100, Math.max(0, (score / 10) * 100));
  const targetOffset = circumference * (1 - pct / 100);

  return (
    <div style={{ position: "relative", width: size, height: size, margin: "0 auto" }}>
      <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} aria-hidden="true">
        <circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          fill="none"
          stroke="var(--eq-bg-neutral-track)"
          strokeWidth={strokeWidth}
        />
        <motion.circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          fill="none"
          stroke={strokeColor}
          strokeWidth={strokeWidth}
          strokeLinecap="round"
          strokeDasharray={circumference}
          initial={{ strokeDashoffset: prefersReduced ? targetOffset : circumference }}
          animate={{ strokeDashoffset: targetOffset }}
          transition={{ duration: 0.85, ease: [0.22, 1, 0.36, 1] }}
          transform={`rotate(-90 ${size / 2} ${size / 2})`}
        />
      </svg>

      <div
        style={{
          position: "absolute",
          inset: 0,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
        }}
      >
        <div
          style={{
            fontFamily: "var(--eq-font-heading)",
            fontSize: 42,
            fontWeight: 800,
            color: strokeColor,
            lineHeight: 1,
          }}
        >
          {animatedScore}
        </div>
        <div style={{ fontSize: 13, fontWeight: 600, color: "var(--eq-text-muted)", marginTop: 4 }}>
          / 10 điểm · {accuracyPct}%
        </div>
      </div>
    </div>
  );
}

function ResultBreakdownDonut({
  correctCount,
  wrongCount,
  unansweredCount,
}: {
  correctCount: number;
  wrongCount: number;
  unansweredCount: number;
}) {
  const prefersReduced = useReducedMotion();
  const total = Math.max(1, correctCount + wrongCount + unansweredCount);
  const size = 136;
  const strokeWidth = 16;
  const radius = (size - strokeWidth) / 2;
  const circumference = 2 * Math.PI * radius;

  const segments = [
    { key: "correct", count: correctCount, color: "var(--eq-status-success-border)", label: "Câu đúng" },
    { key: "wrong", count: wrongCount, color: "var(--eq-status-danger-border)", label: "Câu sai" },
    { key: "unanswered", count: unansweredCount, color: "#cbd5e1", label: "Bỏ trống" },
  ];

  const preparedSegments = segments.reduce<
    { key: string; count: number; color: string; label: string; length: number; dashOffset: number }[]
  >((acc, seg) => {
    const prevTotal = acc.reduce((sum, item) => sum + item.length, 0);
    const length = (seg.count / total) * circumference;
    acc.push({ ...seg, length, dashOffset: -prevTotal });
    return acc;
  }, []);

  return (
    <div style={{ display: "flex", alignItems: "center", gap: 20, flexWrap: "wrap" }}>
      <div style={{ position: "relative", width: size, height: size, flexShrink: 0 }}>
        <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} role="img" aria-label="Biểu đồ tỷ lệ câu đúng và sai">
          <circle
            cx={size / 2}
            cy={size / 2}
            r={radius}
            fill="none"
            stroke="var(--eq-bg-neutral-track)"
            strokeWidth={strokeWidth}
          />
          {preparedSegments.map((seg) => {
            if (seg.count <= 0) return null;
            return (
              <motion.circle
                key={seg.key}
                cx={size / 2}
                cy={size / 2}
                r={radius}
                fill="none"
                stroke={seg.color}
                strokeWidth={strokeWidth}
                strokeDasharray={`${seg.length} ${circumference}`}
                strokeDashoffset={seg.dashOffset}
                transform={`rotate(-90 ${size / 2} ${size / 2})`}
                initial={{ opacity: prefersReduced ? 1 : 0 }}
                animate={{ opacity: 1 }}
                transition={{ duration: 0.45 }}
              />
            );
          })}
        </svg>
        <div
          style={{
            position: "absolute",
            inset: 0,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "center",
          }}
        >
          <strong style={{ fontFamily: "var(--eq-font-heading)", fontSize: 20 }}>{total}</strong>
          <span style={{ fontSize: 11, color: "var(--eq-text-muted)" }}>câu hỏi</span>
        </div>
      </div>

      <div style={{ flex: 1, minWidth: 160, display: "flex", flexDirection: "column", gap: 8 }}>
        {segments.map((seg) => {
          const pct = Math.round((seg.count / total) * 100);
          return (
            <div key={seg.key} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", fontSize: 13 }}>
              <span style={{ display: "inline-flex", alignItems: "center", gap: 8, color: "var(--eq-text-secondary)" }}>
                <span
                  style={{
                    width: 10,
                    height: 10,
                    borderRadius: 99,
                    background: seg.color,
                    display: "inline-block",
                  }}
                />
                {seg.label}
              </span>
              <strong>
                {seg.count} <span style={{ fontWeight: 500, color: "var(--eq-text-muted)" }}>({pct}%)</span>
              </strong>
            </div>
          );
        })}
      </div>
    </div>
  );
}

/**
 * Modern EdTech Quiz Result Page (/result/:attemptId & /quiz/result/:attemptId).
 * Combines Overview Hero (count-up + progress ring), Result Analysis (donut + bars + feedback),
 * Real Actions (retry, review, home, share), and full ReviewQuestionList inline.
 */
export default function QuizResultPage() {
  const { attemptId = "" } = useParams<{ attemptId: string }>();
  const navigate = useNavigate();
  const { pushToast } = useUI();

  const [result, setResult] = useState<AttemptResultDto | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [reloadNonce, setReloadNonce] = useState(0);

  useEffect(() => {
    let active = true;

    const load = async () => {
      setLoading(true);
      setError(null);
      try {
        const res = await attemptService.getAttemptResult(attemptId);
        if (!active) return;
        setResult(res);
      } catch (err) {
        if (!active) return;
        setError(
          err instanceof Error ? err.message : "Không thể tải kết quả bài thi. Vui lòng thử lại.",
        );
      } finally {
        if (active) setLoading(false);
      }
    };

    void load();
    return () => {
      active = false;
    };
  }, [attemptId, reloadNonce]);

  if (loading) {
    return (
      <div style={{ maxWidth: 940, margin: "0 auto", display: "flex", flexDirection: "column", gap: 18 }}>
        <div className="eq-app-skeleton" style={{ height: 290 }} />
        <div className="eq-app-skeleton" style={{ height: 180 }} />
        <div className="eq-app-skeleton" style={{ height: 220 }} />
      </div>
    );
  }

  if (error) {
    return (
      <div className="eq-app-user-card" style={{ maxWidth: 640, margin: "0 auto", padding: 32, textAlign: "center" }}>
        <AlertCircle size={34} color="var(--eq-status-danger-border)" style={{ marginBottom: 10 }} />
        <h2 style={{ margin: "0 0 8px" }}>Đã xảy ra lỗi khi tải kết quả</h2>
        <p style={{ margin: "0 0 18px", color: "var(--eq-text-muted)", fontSize: 14 }}>{error}</p>
        <div style={{ display: "flex", gap: 10, justifyContent: "center", flexWrap: "wrap" }}>
          <button
            type="button"
            className="eq-app-btn-primary"
            style={{ background: "var(--eq-primary-action)" }}
            onClick={() => setReloadNonce((n) => n + 1)}
          >
            <RefreshCw size={16} />
            <span>Thử lại</span>
          </button>
          <Link to="/history" className="eq-app-btn-secondary" style={{ textDecoration: "none" }}>
            Về lịch sử làm bài
          </Link>
        </div>
      </div>
    );
  }

  if (!result) {
    return (
      <div className="eq-app-user-card" style={{ maxWidth: 640, margin: "0 auto", padding: 32, textAlign: "center" }}>
        <h2 style={{ margin: "0 0 8px" }}>Không tìm thấy kết quả bài làm</h2>
        <p style={{ margin: "0 0 18px", color: "var(--eq-text-muted)", fontSize: 14 }}>
          Bài làm có thể chưa được nộp, bạn chưa đăng nhập đúng tài khoản, hoặc mã bài làm không hợp lệ.
        </p>
        <div style={{ display: "flex", gap: 10, justifyContent: "center", flexWrap: "wrap" }}>
          <Link
            to="/history"
            className="eq-app-btn-primary"
            style={{ textDecoration: "none", background: "var(--eq-primary-action)" }}
          >
            Xem Lịch sử làm bài
          </Link>
          <Link to="/learn" className="eq-app-btn-secondary" style={{ textDecoration: "none" }}>
            Về trang Luyện tập
          </Link>
        </div>
      </div>
    );
  }

  const totalQuestions = Math.max(
    result.attempt.totalCount,
    result.reviewItems.length,
    result.correctCount + result.wrongCount + result.unansweredCount,
  );
  const answeredCount = Math.max(0, totalQuestions - result.unansweredCount);
  const completionPct = computeAccuracyPercent(answeredCount, totalQuestions);
  const accuracyPct = computeAccuracyPercent(result.correctCount, totalQuestions);
  const score = result.attempt.score ?? 0;
  const completionSeconds = computeCompletionSeconds(result.attempt);
  const evaluation = evaluatePerformance(
    score,
    accuracyPct,
    result.unansweredCount,
    result.wrongCount,
  );

  const wrongOrUnansweredIds = result.reviewItems
    .filter((item) => !item.isCorrect)
    .map((item) => item.questionId);

  const tonePalette = {
    success: {
      stroke: "var(--eq-status-success-border)",
      bg: "var(--eq-status-success-bg)",
      text: "var(--eq-status-success-text)",
    },
    info: {
      stroke: "var(--eq-primary-quiz)",
      bg: "var(--eq-primary-quiz-soft)",
      text: "var(--eq-primary-quiz)",
    },
    warning: {
      stroke: "var(--eq-status-warning-admin)",
      bg: "#fff4db",
      text: "var(--eq-status-warning-text)",
    },
    danger: {
      stroke: "var(--eq-status-danger-border)",
      bg: "var(--eq-status-danger-bg)",
      text: "var(--eq-status-danger-text)",
    },
  }[evaluation.tone];

  const handleScrollToReview = () => {
    document.getElementById("review-section")?.scrollIntoView({ behavior: "smooth", block: "start" });
  };

  const handleShareResult = async () => {
    const shareText = `Tôi vừa hoàn thành "${result.attempt.quizTitle}" trên EduQuiz với điểm ${score.toFixed(1)}/10 (${result.correctCount}/${totalQuestions} câu đúng · ${accuracyPct}%).`;
    const shareUrl = window.location.href;

    try {
      if (typeof navigator.share === "function") {
        await navigator.share({
          title: `Kết quả EduQuiz · ${result.attempt.quizTitle}`,
          text: shareText,
          url: shareUrl,
        });
        return;
      }
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(`${shareText}\n${shareUrl}`);
        pushToast({
          title: "Đã sao chép kết quả",
          message: "Đường dẫn và tóm tắt điểm số đã được sao chép vào bộ nhớ tạm.",
        });
      }
    } catch {
      // User dismissed share sheet
    }
  };

  const summaryCards = [
    {
      label: "Tổng số câu",
      value: String(totalQuestions),
      icon: <ClipboardList size={18} />,
      bg: "var(--eq-bg-surface-soft)",
      color: "var(--eq-primary-admin)",
    },
    {
      label: "Câu đúng",
      value: String(result.correctCount),
      icon: <CheckCircle2 size={18} />,
      bg: "var(--eq-status-success-bg)",
      color: "var(--eq-status-success-text)",
    },
    {
      label: "Câu sai",
      value: String(result.wrongCount),
      icon: <XCircle size={18} />,
      bg: "var(--eq-status-danger-bg)",
      color: "var(--eq-status-danger-text)",
    },
    {
      label: "Chưa trả lời",
      value: String(result.unansweredCount),
      icon: <HelpCircle size={18} />,
      bg: "var(--eq-bg-user-surface-subtle)",
      color: "var(--eq-text-secondary)",
    },
    {
      label: "Thời gian làm",
      value: formatDurationVi(completionSeconds),
      icon: <Clock size={18} />,
      bg: "var(--eq-bg-user-surface-subtle)",
      color: "var(--eq-primary-quiz)",
    },
    {
      label: "Thời điểm nộp",
      value: formatDateTimeVi(result.attempt.submittedAt),
      icon: <CalendarClock size={18} />,
      bg: "var(--eq-bg-user-surface-subtle)",
      color: "var(--eq-text-secondary)",
    },
  ];

  return (
    <div style={{ maxWidth: 940, margin: "0 auto", display: "flex", flexDirection: "column", gap: 20 }}>
      {/* A. OVERVIEW HERO */}
      <section className="eq-app-user-card" style={{ padding: "28px 24px", textAlign: "center" }}>
        <div style={{ display: "flex", justifyContent: "center", gap: 8, flexWrap: "wrap", marginBottom: 12 }}>
          <span
            className="eq-app-badge-pill"
            style={{ background: "var(--eq-bg-surface-soft)", color: "var(--eq-primary-action)" }}
          >
            {result.attempt.subjectName}
          </span>
          <span
            className="eq-app-badge-pill"
            style={{ background: tonePalette.bg, color: tonePalette.text }}
          >
            <Award size={13} />
            <span>{evaluation.levelLabel}</span>
          </span>
        </div>

        <h1
          style={{
            margin: "0 0 6px",
            fontFamily: "var(--eq-font-heading)",
            fontSize: 24,
            fontWeight: 800,
            lineHeight: 1.3,
          }}
        >
          {result.attempt.quizTitle}
        </h1>
        <p style={{ margin: "0 0 22px", fontSize: 14, color: "var(--eq-text-muted)" }}>
          {evaluation.headline}
        </p>

        {/* Centered Animated Progress Ring + Count-up Score */}
        <ScoreProgressRing
          score={score}
          accuracyPct={accuracyPct}
          strokeColor={tonePalette.stroke}
        />

        {/* 6 Real Overview KPI Cards */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "repeat(auto-fit, minmax(135px, 1fr))",
            gap: 10,
            marginTop: 24,
            textAlign: "left",
          }}
        >
          {summaryCards.map((card, idx) => (
            <motion.div
              key={card.label}
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.22, delay: 0.08 + idx * 0.045 }}
              style={{
                background: card.bg,
                color: card.color,
                borderRadius: "var(--eq-radius-lg)",
                padding: "12px 14px",
                border: "1px solid var(--eq-border-user-card)",
              }}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 6, marginBottom: 6, opacity: 0.9 }}>
                {card.icon}
                <span style={{ fontSize: 11, fontWeight: 600 }}>{card.label}</span>
              </div>
              <div
                style={{
                  fontFamily: "var(--eq-font-heading)",
                  fontSize: card.value.length > 8 ? 13 : 20,
                  fontWeight: 800,
                  lineHeight: 1.25,
                }}
              >
                {card.value}
              </div>
            </motion.div>
          ))}
        </div>
      </section>

      {/* B. RESULT ANALYSIS */}
      <section className="eq-app-result-analysis-grid">
        {/* Donut Chart Card */}
        <div className="eq-app-user-card" style={{ padding: 20 }}>
          <h2 style={{ margin: "0 0 14px", fontFamily: "var(--eq-font-heading)", fontSize: 16, fontWeight: 700 }}>
            Phân bổ kết quả
          </h2>
          <ResultBreakdownDonut
            correctCount={result.correctCount}
            wrongCount={result.wrongCount}
            unansweredCount={result.unansweredCount}
          />
        </div>

        {/* Completion Progress & Feedback Card */}
        <div
          className="eq-app-user-card"
          style={{ padding: 20, display: "flex", flexDirection: "column", justifyContent: "space-between", gap: 14 }}
        >
          <div>
            <h2 style={{ margin: "0 0 14px", fontFamily: "var(--eq-font-heading)", fontSize: 16, fontWeight: 700 }}>
              Đánh giá mức độ hoàn thành
            </h2>

            {/* Completion Bar */}
            <div style={{ marginBottom: 12 }}>
              <div style={{ display: "flex", justifyContent: "space-between", fontSize: 12, marginBottom: 5 }}>
                <span style={{ color: "var(--eq-text-secondary)", fontWeight: 600 }}>Tiến độ hoàn thành</span>
                <strong style={{ color: "var(--eq-primary-admin)" }}>
                  {answeredCount}/{totalQuestions} câu ({completionPct}%)
                </strong>
              </div>
              <div style={{ height: 8, borderRadius: 99, background: "var(--eq-bg-neutral-track)", overflow: "hidden" }}>
                <motion.div
                  initial={{ width: 0 }}
                  animate={{ width: `${completionPct}%` }}
                  transition={{ duration: 0.65, ease: [0.22, 1, 0.36, 1] }}
                  style={{ height: "100%", borderRadius: 99, background: "var(--eq-primary-admin)" }}
                />
              </div>
            </div>

            {/* Accuracy Bar */}
            <div>
              <div style={{ display: "flex", justifyContent: "space-between", fontSize: 12, marginBottom: 5 }}>
                <span style={{ color: "var(--eq-text-secondary)", fontWeight: 600 }}>Tỷ lệ trả lời chính xác</span>
                <strong style={{ color: tonePalette.text }}>
                  {result.correctCount}/{totalQuestions} câu ({accuracyPct}%)
                </strong>
              </div>
              <div style={{ height: 8, borderRadius: 99, background: "var(--eq-bg-neutral-track)", overflow: "hidden" }}>
                <motion.div
                  initial={{ width: 0 }}
                  animate={{ width: `${accuracyPct}%` }}
                  transition={{ duration: 0.75, ease: [0.22, 1, 0.36, 1] }}
                  style={{ height: "100%", borderRadius: 99, background: tonePalette.stroke }}
                />
              </div>
            </div>
          </div>

          <div
            style={{
              padding: "12px 14px",
              borderRadius: "var(--eq-radius-lg)",
              background: tonePalette.bg,
              color: tonePalette.text,
              fontSize: 13,
              lineHeight: 1.55,
            }}
          >
            <strong>Nhận xét: </strong>
            <span>{evaluation.feedback}</span>
          </div>
        </div>
      </section>

      {/* D. ACTION BUTTONS */}
      <section
        className="eq-app-user-card"
        style={{
          padding: 18,
          display: "grid",
          gridTemplateColumns: "repeat(auto-fit, minmax(175px, 1fr))",
          gap: 10,
        }}
      >
        <motion.button
          type="button"
          whileHover={{ y: -1 }}
          whileTap={{ scale: 0.98 }}
          className="eq-app-btn-primary"
          style={{ background: "var(--eq-primary-quiz)", fontSize: 14 }}
          onClick={handleScrollToReview}
        >
          <BookOpen size={16} />
          <span>Xem lại câu trả lời</span>
        </motion.button>

        {result.attempt.quizId && (
          <motion.button
            type="button"
            whileHover={{ y: -1 }}
            whileTap={{ scale: 0.98 }}
            className="eq-app-btn-primary"
            style={{ background: "var(--eq-primary-action)", fontSize: 14 }}
            onClick={() => navigate(`/quiz/${result.attempt.quizId}`)}
          >
            <RotateCcw size={16} />
            <span>Làm lại bài thi</span>
          </motion.button>
        )}

        {result.attempt.quizId && wrongOrUnansweredIds.length > 0 && (
          <motion.button
            type="button"
            whileHover={{ y: -1 }}
            whileTap={{ scale: 0.98 }}
            className="eq-app-btn-primary"
            style={{ background: "var(--eq-status-warning-admin)", fontSize: 14 }}
            onClick={() =>
              navigate(`/quiz/${result.attempt.quizId}`, {
                state: { mode: "RETRY_WRONG", questionIds: wrongOrUnansweredIds },
              })
            }
          >
            <RotateCcw size={16} />
            <span>Làm lại câu sai ({wrongOrUnansweredIds.length})</span>
          </motion.button>
        )}

        <motion.button
          type="button"
          whileHover={{ y: -1 }}
          whileTap={{ scale: 0.98 }}
          className="eq-app-btn-secondary"
          style={{ fontSize: 14 }}
          onClick={() => void handleShareResult()}
        >
          <Share2 size={16} />
          <span>Chia sẻ kết quả</span>
        </motion.button>

        <Link
          to="/practice"
          className="eq-app-btn-secondary"
          style={{ textDecoration: "none", fontSize: 14 }}
        >
          <Home size={16} />
          <span>Quay về trang chủ</span>
        </Link>
      </section>

      {/* C. INLINE REVIEW QUESTION LIST */}
      <section id="review-section" style={{ display: "flex", flexDirection: "column", gap: 14 }}>
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            gap: 12,
            flexWrap: "wrap",
          }}
        >
          <div>
            <h2 style={{ margin: 0, fontFamily: "var(--eq-font-heading)", fontSize: 20, fontWeight: 800 }}>
              Chi tiết bài làm &amp; Giải thích đáp án
            </h2>
            <p style={{ margin: "2px 0 0", fontSize: 13, color: "var(--eq-text-muted)" }}>
              Đối chiếu đáp án đã chọn với đáp án chính xác cho từng câu hỏi
            </p>
          </div>

          <Link
            to={`/result/${attemptId}/review`}
            className="eq-app-btn-secondary"
            style={{ height: 36, padding: "0 12px", fontSize: 13, textDecoration: "none" }}
          >
            <ExternalLink size={14} />
            <span>Mở chế độ toàn trang</span>
          </Link>
        </div>

        <ReviewQuestionList result={result} />
      </section>
    </div>
  );
}
