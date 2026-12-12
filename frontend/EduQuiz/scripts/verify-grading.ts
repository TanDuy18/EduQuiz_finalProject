import assert from "node:assert/strict";
import {
  computeAccuracyPercent,
  computeCompletionSeconds,
  evaluatePerformance,
  formatDurationVi,
  inferQuestionType,
  isAnswerCorrect,
} from "../src/utils/quizGrading.ts";

// 1. SINGLE_CHOICE
assert.equal(isAnswerCorrect(["opt_a"], ["opt_a"]), true, "SINGLE_CHOICE exact match");
assert.equal(isAnswerCorrect(["opt_b"], ["opt_a"]), false, "SINGLE_CHOICE wrong choice");
assert.equal(isAnswerCorrect([], ["opt_a"]), false, "SINGLE_CHOICE unanswered");

// 2. MULTIPLE_CHOICE exact set matching (order-independent, rejects partial & extra)
assert.equal(
  isAnswerCorrect(["opt_c", "opt_a"], ["opt_a", "opt_c"]),
  true,
  "MULTIPLE_CHOICE exact set match regardless of order",
);
assert.equal(
  isAnswerCorrect(["opt_a"], ["opt_a", "opt_c"]),
  false,
  "MULTIPLE_CHOICE partial selection must be false",
);
assert.equal(
  isAnswerCorrect(["opt_a", "opt_b", "opt_c"], ["opt_a", "opt_c"]),
  false,
  "MULTIPLE_CHOICE extra wrong selection must be false",
);
assert.equal(
  isAnswerCorrect(["opt_a", "opt_a"], ["opt_a", "opt_c"]),
  false,
  "MULTIPLE_CHOICE duplicate single selection must be false",
);

// 3. TRUE_FALSE
assert.equal(
  inferQuestionType([{ content: "Đúng" }, { content: "Sai" }], 1),
  "TRUE_FALSE",
  "Infers TRUE_FALSE from Vietnamese labels",
);
assert.equal(
  inferQuestionType([{ content: "True" }, { content: "False" }], 1),
  "TRUE_FALSE",
  "Infers TRUE_FALSE from English labels",
);
assert.equal(
  inferQuestionType([{ content: "A" }, { content: "B" }, { content: "C" }], 2),
  "MULTIPLE_CHOICE",
  "Infers MULTIPLE_CHOICE when correctCount > 1",
);
assert.equal(isAnswerCorrect(["tf_true"], ["tf_true"]), true, "TRUE_FALSE correct");
assert.equal(isAnswerCorrect(["tf_false"], ["tf_true"]), false, "TRUE_FALSE wrong");

// 4. Accuracy & Duration & Performance evaluation
assert.equal(computeAccuracyPercent(8, 10), 80);
assert.equal(computeAccuracyPercent(0, 0), 0);

const duration = computeCompletionSeconds({
  startedAt: "2026-12-11T07:00:00.000Z",
  submittedAt: "2026-12-11T07:05:30.000Z",
  durationSeconds: 900,
  remainingSeconds: 570,
});
assert.equal(duration, 330);
assert.equal(formatDurationVi(duration), "5 phút 30 giây");
assert.equal(formatDurationVi(null), "Chưa ghi nhận");

assert.equal(evaluatePerformance(9.0, 90, 0, 1).levelLabel, "Xuất sắc");
assert.equal(evaluatePerformance(7.5, 75, 0, 2).levelLabel, "Khá giỏi");
assert.equal(evaluatePerformance(5.5, 55, 1, 3).levelLabel, "Đạt yêu cầu");
assert.equal(evaluatePerformance(3.0, 30, 2, 5).levelLabel, "Cần ôn tập thêm");

console.log("ALL GRADING & EVALUATION CHECKS PASSED");
