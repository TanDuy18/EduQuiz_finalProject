import type { AttemptRecord } from "../types/attempt";
import type { QuestionType } from "../types/quiz";

export interface PerformanceEvaluation {
  levelLabel: string;
  tone: "success" | "info" | "warning" | "danger";
  headline: string;
  feedback: string;
}

/**
 * Exact set comparison for SINGLE_CHOICE, MULTIPLE_CHOICE, and TRUE_FALSE.
 * Multiple Choice requires selecting ALL correct options and ZERO wrong options.
 */
export function isAnswerCorrect(
  selectedOptionIds: readonly string[],
  correctOptionIds: readonly string[],
): boolean {
  const correctSet = new Set(correctOptionIds.filter(Boolean));
  const selectedSet = new Set(selectedOptionIds.filter(Boolean));
  if (correctSet.size === 0 || selectedSet.size === 0) return false;
  if (selectedSet.size !== correctSet.size) return false;
  for (const id of correctSet) {
    if (!selectedSet.has(id)) return false;
  }
  return true;
}

export function inferQuestionType(
  options: readonly { content: string }[],
  correctCount: number,
  explicitType?: QuestionType,
): QuestionType {
  if (explicitType) return explicitType;
  if (correctCount > 1) return "MULTIPLE_CHOICE";
  if (options.length === 2) {
    const normalized = options.map((o) => o.content.trim().toLowerCase());
    const isTf =
      (normalized.includes("đúng") && normalized.includes("sai")) ||
      (normalized.includes("true") && normalized.includes("false"));
    if (isTf) return "TRUE_FALSE";
  }
  return "SINGLE_CHOICE";
}

export function getQuestionTypeLabel(type?: QuestionType): string {
  if (type === "MULTIPLE_CHOICE") return "Nhiều đáp án";
  if (type === "TRUE_FALSE") return "Đúng / Sai";
  return "Một đáp án";
}

export function computeAccuracyPercent(correctCount: number, totalCount: number): number {
  if (totalCount <= 0) return 0;
  return Math.min(100, Math.max(0, Math.round((correctCount / totalCount) * 100)));
}

export function computeCompletionSeconds(
  attempt: Pick<AttemptRecord, "startedAt" | "submittedAt" | "durationSeconds" | "remainingSeconds">,
): number | null {
  if (attempt.startedAt && attempt.submittedAt) {
    const startMs = Date.parse(attempt.startedAt);
    const endMs = Date.parse(attempt.submittedAt);
    if (!Number.isNaN(startMs) && !Number.isNaN(endMs) && endMs > startMs) {
      const diffSec = Math.round((endMs - startMs) / 1000);
      if (diffSec > 0 && diffSec < 24 * 3600) {
        return diffSec;
      }
    }
  }
  if (
    attempt.durationSeconds > 0 &&
    attempt.remainingSeconds >= 0 &&
    attempt.remainingSeconds < attempt.durationSeconds
  ) {
    return attempt.durationSeconds - attempt.remainingSeconds;
  }
  return null;
}

export function formatDurationVi(totalSeconds: number | null): string {
  if (totalSeconds === null || totalSeconds < 0) return "Chưa ghi nhận";
  if (totalSeconds < 60) return `${totalSeconds} giây`;
  const hours = Math.floor(totalSeconds / 3600);
  const mins = Math.floor((totalSeconds % 3600) / 60);
  const secs = totalSeconds % 60;
  if (hours > 0) {
    return `${hours} giờ ${mins} phút`;
  }
  return secs > 0 ? `${mins} phút ${secs} giây` : `${mins} phút`;
}

export function formatDateTimeVi(iso: string | null | undefined): string {
  if (!iso) return "Chưa ghi nhận";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "Chưa ghi nhận";
  const dd = String(d.getDate()).padStart(2, "0");
  const mm = String(d.getMonth() + 1).padStart(2, "0");
  const yyyy = d.getFullYear();
  const hh = String(d.getHours()).padStart(2, "0");
  const min = String(d.getMinutes()).padStart(2, "0");
  return `${dd}/${mm}/${yyyy} · ${hh}:${min}`;
}

export function evaluatePerformance(
  score10: number,
  accuracyPct: number,
  unansweredCount: number,
  wrongCount: number,
): PerformanceEvaluation {
  if (score10 >= 8.5) {
    return {
      levelLabel: "Xuất sắc",
      tone: "success",
      headline: "Kết quả rất ấn tượng!",
      feedback:
        wrongCount === 0 && unansweredCount === 0
          ? "Bạn đã trả lời chính xác toàn bộ câu hỏi trong bài thi này. Hãy thử sức với đề khó hơn để nâng cao trình độ."
          : `Bạn đạt độ chính xác ${accuracyPct}%. Hãy xem nhanh ${wrongCount + unansweredCount} câu chưa trọn điểm để đạt mức hoàn hảo.`,
    };
  }
  if (score10 >= 7.0) {
    return {
      levelLabel: "Khá giỏi",
      tone: "info",
      headline: "Nền tảng kiến thức vững vàng",
      feedback:
        unansweredCount > 0
          ? `Bạn đạt ${accuracyPct}% câu đúng nhưng còn bỏ trống ${unansweredCount} câu. Cân đối thời gian làm bài sẽ giúp điểm số tăng rõ rệt.`
          : `Bạn đã làm đúng ${accuracyPct}% số câu. Xem lại giải thích ở ${wrongCount} câu sai bên dưới để khắc phục triệt để lỗ hổng.`,
    };
  }
  if (score10 >= 5.0) {
    return {
      levelLabel: "Đạt yêu cầu",
      tone: "warning",
      headline: "Hoàn thành mức cơ bản",
      feedback:
        unansweredCount > 0
          ? `Còn ${wrongCount} câu sai và ${unansweredCount} câu chưa trả lời. Hãy rà soát lại phần giải thích và dùng nút "Làm lại câu sai" để củng cố.`
          : `Bạn còn nhầm lẫn ở ${wrongCount} câu hỏi. Đọc kỹ giải thích từng câu và luyện lại các câu sai để cải thiện điểm số.`,
    };
  }
  return {
    levelLabel: "Cần ôn tập thêm",
    tone: "danger",
    headline: "Cần củng cố kiến thức nền",
    feedback:
      unansweredCount > 0
        ? `Bạn mới đạt ${accuracyPct}% câu đúng và bỏ trống ${unansweredCount} câu. Hãy xem kỹ đáp án đúng bên dưới rồi làm lại bài theo chế độ luyện tập.`
        : `Độ chính xác hiện tại là ${accuracyPct}%. Đừng nản chí — hãy đọc kỹ giải thích từng câu bên dưới và thử làm lại ngay.`,
  };
}
