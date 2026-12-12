import { AlertCircle, ArrowLeft, RefreshCw } from "lucide-react";
import { useEffect, useState } from "react";
import { useNavigate, useParams } from "react-router-dom";
import ReviewQuestionList from "../../components/quiz/ReviewQuestionList";
import { attemptService } from "../../services/attemptService";
import type { AttemptResultDto } from "../../types/attempt";

/** Full-page Review Answers view (/result/:attemptId/review & /quiz/result/:attemptId/review) */
export default function QuizReviewAnswersPage() {
  const { attemptId = "" } = useParams<{ attemptId: string }>();
  const navigate = useNavigate();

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
          err instanceof Error ? err.message : "Không thể tải dữ liệu xem lại đáp án.",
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
      <div style={{ maxWidth: 900, margin: "0 auto", display: "flex", flexDirection: "column", gap: 14 }}>
        <div className="eq-app-skeleton" style={{ height: 76 }} />
        <div className="eq-app-skeleton" style={{ height: 240 }} />
        <div className="eq-app-skeleton" style={{ height: 240 }} />
      </div>
    );
  }

  if (error) {
    return (
      <div className="eq-app-user-card" style={{ maxWidth: 640, margin: "0 auto", padding: 32, textAlign: "center" }}>
        <AlertCircle size={32} color="var(--eq-status-danger-border)" style={{ marginBottom: 10 }} />
        <h2 style={{ margin: "0 0 8px" }}>Không thể tải bài làm</h2>
        <p style={{ margin: "0 0 18px", color: "var(--eq-text-muted)", fontSize: 14 }}>{error}</p>
        <button
          type="button"
          className="eq-app-btn-primary"
          style={{ background: "var(--eq-primary-action)" }}
          onClick={() => setReloadNonce((n) => n + 1)}
        >
          <RefreshCw size={16} />
          <span>Thử lại</span>
        </button>
      </div>
    );
  }

  if (!result) {
    return (
      <div className="eq-app-user-card" style={{ maxWidth: 640, margin: "0 auto", padding: 32, textAlign: "center" }}>
        <h2 style={{ margin: "0 0 8px" }}>Không tìm thấy dữ liệu bài làm</h2>
        <p style={{ margin: "0 0 18px", color: "var(--eq-text-muted)", fontSize: 14 }}>
          Bài làm chưa được nộp hoặc không tồn tại.
        </p>
        <button
          type="button"
          className="eq-app-btn-primary"
          style={{ background: "var(--eq-primary-action)" }}
          onClick={() => navigate("/history")}
        >
          Quay về Lịch sử
        </button>
      </div>
    );
  }

  return (
    <div style={{ maxWidth: 900, margin: "0 auto", display: "flex", flexDirection: "column", gap: 18 }}>
      {/* Header */}
      <div
        className="eq-app-user-card"
        style={{
          padding: "16px 20px",
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          flexWrap: "wrap",
          gap: 12,
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
          <button
            type="button"
            className="eq-app-btn-secondary"
            style={{ height: 36, padding: "0 12px", fontSize: 13 }}
            onClick={() => navigate(`/result/${attemptId}`)}
          >
            <ArrowLeft size={16} />
            <span>Kết quả</span>
          </button>
          <div>
            <h1 style={{ margin: 0, fontFamily: "var(--eq-font-heading)", fontSize: 19 }}>
              Xem giải thích đáp án
            </h1>
            <div style={{ fontSize: 12, color: "var(--eq-text-muted)" }}>
              {result.attempt.quizTitle} · Điểm {(result.attempt.score ?? 0).toFixed(1)}/10 · {result.correctCount}/{result.attempt.totalCount} câu đúng
            </div>
          </div>
        </div>
      </div>

      <ReviewQuestionList result={result} />
    </div>
  );
}
