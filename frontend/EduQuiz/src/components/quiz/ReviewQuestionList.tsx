import { motion } from "framer-motion";
import { CheckCircle2, Flag, HelpCircle, XCircle } from "lucide-react";
import { useMemo, useState } from "react";
import type { AttemptResultDto } from "../../types/attempt";
import { getQuestionTypeLabel, inferQuestionType } from "../../utils/quizGrading";
import AnswerOptionList from "./AnswerOptionList";
import ReportErrorSheet from "./ReportErrorSheet";

export type ReviewFilter = "ALL" | "CORRECT" | "WRONG" | "UNANSWERED";

interface ReviewQuestionListProps {
  result: AttemptResultDto;
  initialFilter?: ReviewFilter;
}

/**
 * Shared Review Question List used by both QuizResultPage (#review-section) and QuizReviewAnswersPage.
 * Displays full prompt, all options, user selection, correct answer(s), status, question type, and explanation.
 */
export default function ReviewQuestionList({
  result,
  initialFilter = "ALL",
}: ReviewQuestionListProps) {
  const [filter, setFilter] = useState<ReviewFilter>(initialFilter);
  const [reportTarget, setReportTarget] = useState<{ id: string; label: string } | null>(null);

  const filteredItems = useMemo(() => {
    return result.reviewItems.filter((item) => {
      if (filter === "CORRECT") return item.isCorrect;
      if (filter === "WRONG") return !item.isCorrect && !item.isUnanswered;
      if (filter === "UNANSWERED") return item.isUnanswered;
      return true;
    });
  }, [result, filter]);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
      {/* Filter Pills */}
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap", alignItems: "center" }}>
        {(
          [
            { key: "ALL", label: `Tất cả (${result.reviewItems.length})` },
            { key: "CORRECT", label: `Đúng (${result.correctCount})` },
            { key: "WRONG", label: `Sai (${result.wrongCount})` },
            { key: "UNANSWERED", label: `Bỏ trống (${result.unansweredCount})` },
          ] as const
        ).map((tab) => {
          const active = filter === tab.key;
          return (
            <button
              key={tab.key}
              type="button"
              onClick={() => setFilter(tab.key)}
              style={{
                border: active ? "none" : "1px solid var(--eq-border-user-card)",
                borderRadius: "var(--eq-radius-full)",
                padding: "7px 14px",
                fontSize: 13,
                fontWeight: 600,
                background: active ? "var(--eq-primary-quiz)" : "var(--eq-bg-surface)",
                color: active ? "#fff" : "var(--eq-text-secondary)",
                transition: "background-color 0.15s ease, color 0.15s ease",
              }}
            >
              {tab.label}
            </button>
          );
        })}
      </div>

      {/* Question Cards */}
      {filteredItems.length === 0 ? (
        <div
          className="eq-app-user-card"
          style={{ padding: 28, textAlign: "center", color: "var(--eq-text-muted)", fontSize: 14 }}
        >
          Không có câu hỏi nào trong nhóm lọc này.
        </div>
      ) : (
        filteredItems.map((item, idx) => {
          const correctOptions = item.options.filter((o) => o.isCorrect);
          const correctIds = correctOptions.map((o) => o.id);
          const selectedOptions = item.options.filter((o) => item.selectedOptionIds.includes(o.id));
          const qType = inferQuestionType(item.options, correctIds.length, item.questionType);

          const statusLabel = item.isUnanswered
            ? "Bỏ trống"
            : item.isCorrect
              ? "Chính xác"
              : "Chưa đúng";
          const statusBg = item.isUnanswered
            ? "var(--eq-bg-user-surface-subtle)"
            : item.isCorrect
              ? "var(--eq-status-success-bg)"
              : "var(--eq-status-danger-bg)";
          const statusColor = item.isUnanswered
            ? "var(--eq-text-secondary)"
            : item.isCorrect
              ? "var(--eq-status-success-text)"
              : "var(--eq-status-danger-text)";
          const accentBorder = item.isUnanswered
            ? "var(--eq-border-btn-secondary)"
            : item.isCorrect
              ? "var(--eq-status-success-border)"
              : "var(--eq-status-danger-border)";

          return (
            <motion.article
              key={item.questionId}
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.2, delay: Math.min(idx * 0.03, 0.24) }}
              className="eq-app-user-card"
              style={{
                padding: 20,
                borderLeft: `4px solid ${accentBorder}`,
              }}
            >
              {/* Meta Header */}
              <div
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  gap: 10,
                  marginBottom: 12,
                  flexWrap: "wrap",
                }}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>
                  <span
                    className="eq-app-badge-pill"
                    style={{ background: "var(--eq-primary-quiz-soft)", color: "var(--eq-primary-quiz)" }}
                  >
                    Câu {item.orderIndex}
                  </span>
                  <span
                    className="eq-app-badge-pill"
                    style={{ background: statusBg, color: statusColor }}
                  >
                    {item.isUnanswered ? (
                      <HelpCircle size={12} />
                    ) : item.isCorrect ? (
                      <CheckCircle2 size={12} />
                    ) : (
                      <XCircle size={12} />
                    )}
                    <span>{statusLabel}</span>
                  </span>
                  <span
                    className="eq-app-badge-pill"
                    style={{
                      background: "var(--eq-bg-user-surface-subtle)",
                      color: "var(--eq-text-muted)",
                    }}
                  >
                    {getQuestionTypeLabel(qType)}
                  </span>
                </div>

                <button
                  type="button"
                  onClick={() =>
                    setReportTarget({
                      id: item.questionId,
                      label: `Câu ${item.orderIndex} · ${result.attempt.quizTitle}`,
                    })
                  }
                  style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: 5,
                    border: "1px solid var(--eq-border-user-card)",
                    background: "var(--eq-bg-surface)",
                    borderRadius: "var(--eq-radius-full)",
                    padding: "4px 10px",
                    fontSize: 12,
                    color: "var(--eq-text-muted)",
                    fontWeight: 600,
                  }}
                >
                  <Flag size={13} />
                  <span>Báo lỗi</span>
                </button>
              </div>

              {/* Prompt */}
              <h3
                style={{
                  margin: "0 0 12px",
                  fontSize: 16,
                  fontWeight: 600,
                  lineHeight: 1.55,
                  color: "var(--eq-text-primary)",
                }}
              >
                {item.content}
              </h3>

              {/* Concise User vs Correct Summary */}
              <div
                style={{
                  display: "flex",
                  flexWrap: "wrap",
                  gap: 14,
                  marginBottom: 14,
                  padding: "8px 12px",
                  borderRadius: "var(--eq-radius-md)",
                  background: "var(--eq-bg-user-surface-subtle)",
                  fontSize: 12,
                  color: "var(--eq-text-secondary)",
                }}
              >
                <span>
                  Đáp án của bạn:{" "}
                  <strong style={{ color: statusColor }}>
                    {selectedOptions.length > 0
                      ? selectedOptions.map((o) => o.label).join(", ")
                      : "Chưa trả lời"}
                  </strong>
                </span>
                <span>·</span>
                <span>
                  Đáp án chính xác:{" "}
                  <strong style={{ color: "var(--eq-status-success-text)" }}>
                    {correctOptions.length > 0
                      ? correctOptions.map((o) => o.label).join(", ")
                      : "—"}
                  </strong>
                </span>
              </div>

              {/* Options + Explanation */}
              <AnswerOptionList
                options={item.options}
                selectedIds={item.selectedOptionIds}
                correctIds={correctIds}
                questionType={qType}
                explanation={item.explanation}
                mode="REVIEW"
              />
            </motion.article>
          );
        })
      )}

      <ReportErrorSheet
        open={Boolean(reportTarget)}
        questionId={reportTarget?.id ?? null}
        questionLabel={reportTarget?.label}
        onClose={() => setReportTarget(null)}
      />
    </div>
  );
}
