import { motion } from "framer-motion";
import { Check, CheckCircle2, Info, XCircle } from "lucide-react";
import type { QuestionOptionExamDto, QuestionOptionRecord, QuestionType } from "../../types/quiz";

interface AnswerOptionListProps {
  options: (QuestionOptionExamDto | QuestionOptionRecord)[];
  selectedIds: string[];
  mode: "EXAM" | "REVIEW";
  questionType?: QuestionType;
  correctIds?: string[];
  explanation?: string;
  disabled?: boolean;
  onSelect?: (optionId: string) => void;
}

/**
 * Supports SINGLE_CHOICE, MULTIPLE_CHOICE, and TRUE_FALSE across EXAM and REVIEW modes.
 * In REVIEW mode, correct options are ALWAYS highlighted green and wrong user picks red.
 */
export default function AnswerOptionList({
  options,
  selectedIds,
  mode,
  questionType = "SINGLE_CHOICE",
  correctIds = [],
  explanation,
  disabled = false,
  onSelect,
}: AnswerOptionListProps) {
  const isMultiple = questionType === "MULTIPLE_CHOICE";
  const interactive = mode === "EXAM" && !disabled;

  return (
    <div className="eq-app-answer-list">
      {mode === "EXAM" && isMultiple && (
        <div
          style={{
            display: "inline-flex",
            alignItems: "center",
            gap: 6,
            fontSize: 12,
            fontWeight: 600,
            color: "var(--eq-primary-quiz)",
            marginBottom: 2,
          }}
        >
          <Info size={14} />
          <span>Câu hỏi nhiều lựa chọn — hãy chọn tất cả đáp án đúng</span>
        </div>
      )}

      {options.map((opt) => {
        const isSelected = selectedIds.includes(opt.id);
        const isCorrect = mode === "REVIEW" && correctIds.includes(opt.id);
        const isWrong = mode === "REVIEW" && isSelected && !isCorrect;

        let stateClass = "";
        if (mode === "REVIEW") {
          if (isCorrect) stateClass = "correct";
          else if (isWrong) stateClass = "wrong";
        } else if (isSelected) {
          stateClass = "selected";
        }

        let reviewTag: { text: string; bg: string; color: string; icon: "check" | "wrong" } | null =
          null;
        if (mode === "REVIEW") {
          if (isCorrect && isSelected) {
            reviewTag = {
              text: "Bạn chọn · Đúng",
              bg: "#bbf7d0",
              color: "var(--eq-status-success-text-dark)",
              icon: "check",
            };
          } else if (isCorrect) {
            reviewTag = {
              text: "Đáp án đúng",
              bg: "#bbf7d0",
              color: "var(--eq-status-success-text-dark)",
              icon: "check",
            };
          } else if (isWrong) {
            reviewTag = {
              text: "Bạn chọn · Sai",
              bg: "#fecdd3",
              color: "var(--eq-status-danger-text-dark)",
              icon: "wrong",
            };
          }
        }

        return (
          <motion.button
            key={opt.id}
            type="button"
            disabled={disabled || mode === "REVIEW"}
            className={`eq-app-answer-item ${stateClass}`}
            whileHover={interactive ? { scale: 1.008, y: -1 } : undefined}
            whileTap={interactive ? { scale: 0.99 } : undefined}
            transition={{ duration: 0.14 }}
            onClick={() => onSelect?.(opt.id)}
            aria-pressed={mode === "EXAM" ? isSelected : undefined}
          >
            <span
              className="eq-app-answer-badge"
              style={isMultiple ? { borderRadius: 8 } : undefined}
            >
              {isMultiple && isSelected && mode === "EXAM" ? <Check size={15} strokeWidth={3} /> : opt.label}
            </span>
            <span style={{ flex: 1, lineHeight: 1.45 }}>{opt.content}</span>

            {reviewTag && (
              <span
                style={{
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 4,
                  flexShrink: 0,
                  padding: "3px 9px",
                  borderRadius: "var(--eq-radius-full)",
                  background: reviewTag.bg,
                  color: reviewTag.color,
                  fontSize: 11,
                  fontWeight: 700,
                }}
              >
                {reviewTag.icon === "check" ? <CheckCircle2 size={13} /> : <XCircle size={13} />}
                <span>{reviewTag.text}</span>
              </span>
            )}
          </motion.button>
        );
      })}

      {mode === "REVIEW" && explanation && (
        <div className="eq-app-explanation-box">
          <strong>Giải thích: </strong>
          <span>{explanation}</span>
        </div>
      )}
    </div>
  );
}
