import type {
  AttemptAnswerRecord,
  AttemptRecord,
  AttemptResultDto,
  AttemptReviewItemDto,
  AttemptStatus,
  BackendInProgressAttemptDto,
  CreateQuestionReportPayload,
  QuestionReportReason,
  QuestionReportRecord,
  QuizExamSessionDto,
} from "../types/attempt";
import type { QuestionExamDto, QuestionOptionRecord, QuestionRecord, QuestionType, QuizMode } from "../types/quiz";
import { ApiError, apiFetch, tokenStore } from "../utils/api";
import { inferQuestionType, isAnswerCorrect } from "../utils/quizGrading";
import type { IAttemptService } from "./contracts/IAttemptService";
import { quizService } from "./quizService";
import { idbEngine } from "./storage/indexedDbEngine";
import { prefsStorage } from "./storage/prefsStorage";

const REASON_LABELS: Record<QuestionReportReason, string> = {
  WRONG_ANSWER: "Đáp án sai",
  WRONG_OR_MISSING_PROMPT: "Đề bài sai hoặc thiếu",
  TYPO: "Lỗi chính tả",
  BROKEN_FORMULA_OR_IMAGE: "Công thức hoặc hình bị lỗi",
  OTHER: "Lý do khác",
};

const OPTION_LABELS: ("A" | "B" | "C" | "D")[] = ["A", "B", "C", "D"];
const REMOTE_ATT_PREFIX = "remote_att_";

// Backend PlayDto mirrors (QuizPlayController.java)
interface BackendOptionDto {
  id: number;
  content: string;
}

interface BackendPlayQuestionDto {
  id: number;
  content: string;
  type: QuestionType;
  multiple: boolean;
  options: BackendOptionDto[];
  selectedOptionIds: number[];
  correctIndexes: number[] | null;
  explanation: string | null;
}

interface BackendAttemptDto {
  attemptId: number;
  mode: "PRACTICE" | "MOD_EXAM" | "ASSIGNED";
  expiresAt: string | null;
  resumed: boolean;
  questions: BackendPlayQuestionDto[];
}

interface BackendResultQuestionDto {
  questionId: number;
  content: string;
  options: BackendOptionDto[];
  selectedOptionIds: number[];
  correctOptionIds: number[];
  correct: boolean | null;
  explanation: string | null;
}

interface BackendResultDto {
  attemptId: number;
  status: AttemptStatus | "ABANDONED";
  correctCount: number;
  totalCount: number;
  score: number;
  totalScore: number;
  score10: number;
  questions: BackendResultQuestionDto[];
}

function canUseBackend(): boolean {
  return Boolean(tokenStore.get()) && import.meta.env.VITE_USE_MOCK !== "true";
}

function parseRemoteAttemptId(attemptId: string): number | null {
  if (attemptId.startsWith(REMOTE_ATT_PREFIX)) {
    const n = Number(attemptId.slice(REMOTE_ATT_PREFIX.length));
    return Number.isInteger(n) && n > 0 ? n : null;
  }
  return /^\d+$/.test(attemptId) ? Number(attemptId) : null;
}

/** Handles 204 No Content endpoints (PUT /answers, POST /reports) without modifying locked utils/api.ts */
async function apiFetchNoContent(path: string, options: RequestInit = {}): Promise<void> {
  const baseUrl = import.meta.env.VITE_API_URL ?? "";
  const headers = new Headers(options.headers);
  headers.set("Content-Type", "application/json");
  const token = tokenStore.get();
  if (token) headers.set("Authorization", `Bearer ${token}`);
  const res = await fetch(`${baseUrl}${path}`, { ...options, headers });
  if (!res.ok) throw new ApiError(res.status, `API lỗi ${res.status}`);
}

/** Anti-leak projection: strips isCorrect & explanation before sending to QuizPlayer UI */
function toExamDto(q: QuestionRecord): QuestionExamDto {
  return {
    id: q.id,
    orderIndex: q.orderIndex,
    content: q.content,
    type: q.type,
    difficulty: q.difficulty,
    options: q.options.map((o) => ({
      id: o.id,
      label: o.label,
      content: o.content,
      orderIndex: o.orderIndex,
    })),
  };
}

interface PersistedRemoteAttemptMeta {
  quizId: string;
  quizTitle: string;
  subjectName: string;
  mode?: QuizMode | "RETRY_WRONG" | "PROCTORED";
  startedAt?: string;
  submittedAt?: string | null;
  durationSeconds?: number;
  remainingSeconds?: number;
  questionTypes?: Record<string, QuestionType>;
}

const REMOTE_META_STORAGE_KEY = "eq_remote_attempt_meta_v1";

function readRemoteMetaMap(): Record<string, PersistedRemoteAttemptMeta> {
  try {
    const raw = localStorage.getItem(REMOTE_META_STORAGE_KEY);
    return raw ? (JSON.parse(raw) as Record<string, PersistedRemoteAttemptMeta>) : {};
  } catch {
    return {};
  }
}

function saveRemoteMeta(attemptId: string, patch: Partial<PersistedRemoteAttemptMeta>): PersistedRemoteAttemptMeta {
  const all = readRemoteMetaMap();
  const prev = all[attemptId] ?? { quizId: "", quizTitle: "", subjectName: "" };
  const merged: PersistedRemoteAttemptMeta = {
    ...prev,
    ...patch,
    questionTypes: { ...(prev.questionTypes ?? {}), ...(patch.questionTypes ?? {}) },
  };
  all[attemptId] = merged;
  const keys = Object.keys(all);
  if (keys.length > 100) {
    for (const k of keys.slice(0, keys.length - 100)) delete all[k];
  }
  try {
    localStorage.setItem(REMOTE_META_STORAGE_KEY, JSON.stringify(all));
  } catch {
    // Ignore storage quota errors
  }
  remoteMetaCache.set(attemptId, merged);
  return merged;
}

function getRemoteMeta(attemptId: string): PersistedRemoteAttemptMeta | undefined {
  const mem = remoteMetaCache.get(attemptId);
  if (mem) return mem;
  const persisted = readRemoteMetaMap()[attemptId];
  if (persisted) remoteMetaCache.set(attemptId, persisted);
  return persisted;
}

function mapBackendResult(
  dto: BackendResultDto,
  attemptId: string,
  meta?: PersistedRemoteAttemptMeta,
): AttemptResultDto {
  let wrongCount = 0;
  let unansweredCount = 0;

  const reviewItems: AttemptReviewItemDto[] = dto.questions.map((q, idx) => {
    const correctIds = (q.correctOptionIds ?? []).map(String);
    const correctSet = new Set(correctIds);
    const selected = (q.selectedOptionIds ?? []).map(String);
    const isUnanswered = selected.length === 0;
    const isCorrect =
      q.correct !== null && q.correct !== undefined
        ? Boolean(q.correct)
        : isAnswerCorrect(selected, correctIds);
    if (isUnanswered) unansweredCount++;
    else if (!isCorrect) wrongCount++;

    if (meta?.quizId) remoteQuestionQuizMap.set(String(q.questionId), meta.quizId);

    const options: QuestionOptionRecord[] = q.options.map((o, oIdx) => ({
      id: String(o.id),
      label: OPTION_LABELS[oIdx] ?? "D",
      content: o.content,
      isCorrect: correctSet.has(String(o.id)),
      orderIndex: oIdx + 1,
    }));

    const questionType = inferQuestionType(
      options,
      correctSet.size,
      meta?.questionTypes?.[String(q.questionId)],
    );

    return {
      questionId: String(q.questionId),
      orderIndex: idx + 1,
      content: q.content,
      questionType,
      options,
      selectedOptionIds: selected,
      isCorrect,
      isUnanswered,
      explanation: q.explanation ?? "Chưa có giải thích chi tiết cho câu hỏi này.",
    };
  });

  const attempt: AttemptRecord = {
    id: attemptId,
    quizId: meta?.quizId ?? "",
    quizTitle: meta?.quizTitle || `Bài làm #${dto.attemptId}`,
    subjectName: meta?.subjectName || "EduQuiz",
    userId: "remote_user",
    mode: meta?.mode ?? "MOD_EXAM",
    status: dto.status === "EXPIRED" ? "EXPIRED" : "SUBMITTED",
    startedAt: meta?.startedAt ?? "",
    submittedAt: meta?.submittedAt ?? null,
    durationSeconds: meta?.durationSeconds ?? 0,
    remainingSeconds: meta?.remainingSeconds ?? 0,
    answeredCount: dto.totalCount - unansweredCount,
    correctCount: dto.correctCount,
    totalCount: dto.totalCount,
    score: dto.score10,
    totalScore: 10,
    dataSource: "BACKEND_SEEDER",
  };

  return {
    attempt,
    correctCount: dto.correctCount,
    wrongCount,
    unansweredCount,
    percentileBeat: 0,
    reviewItems,
  };
}

const submittedIdempotencyCache = new Map<string, AttemptResultDto>();
const remoteInProgressCache = new Map<string, AttemptRecord>();
// ponytail: remote metadata backed by localStorage (capped at 100 entries) until Backend ResultDto returns quizTitle/subjectName/timestamps
const remoteMetaCache = new Map<string, PersistedRemoteAttemptMeta>();
const remoteQuestionQuizMap = new Map<string, string>();
const remoteAnswersCache = new Map<string, Map<string, string[]>>();
const remoteBookmarks = new Set<string>();

export const attemptService: IAttemptService = {
  async getInProgressAttempts(): Promise<AttemptRecord[]> {
    const localInProgress = await idbEngine.getByIndex("attempts", "by_status", "IN_PROGRESS");

    if (canUseBackend()) {
      try {
        const remote = await apiFetch<BackendInProgressAttemptDto[]>("/api/v1/attempts/in-progress");
        remoteInProgressCache.clear();
        const mapped: AttemptRecord[] = remote.map((r) => {
          const rec: AttemptRecord = {
            id: `${REMOTE_ATT_PREFIX}${r.attemptId}`,
            quizId: String(r.quizId),
            quizTitle: r.title,
            subjectName: "Backend DB",
            userId: "remote_user",
            mode: "PRACTICE",
            status: "IN_PROGRESS",
            startedAt: r.startedAt,
            submittedAt: null,
            durationSeconds: 5400,
            remainingSeconds: 2700,
            answeredCount: r.answered,
            correctCount: null,
            totalCount: r.total,
            score: null,
            totalScore: 10,
            dataSource: "BACKEND_SEEDER",
          };
          remoteInProgressCache.set(rec.id, rec);
          saveRemoteMeta(rec.id, {
            quizId: rec.quizId,
            quizTitle: rec.quizTitle,
            subjectName: rec.subjectName,
            startedAt: rec.startedAt,
          });
          return rec;
        });
        const seen = new Set(mapped.map((m) => m.id));
        return [...mapped, ...localInProgress.filter((l) => !seen.has(l.id))];
      } catch {
        // Fallback gracefully to local IndexedDB store
      }
    }

    return localInProgress.sort((a, b) => b.startedAt.localeCompare(a.startedAt));
  },

  async getAttemptHistory(status: AttemptStatus | "ALL" = "ALL"): Promise<AttemptRecord[]> {
    const list =
      status === "ALL"
        ? await idbEngine.getAll("attempts")
        : await idbEngine.getByIndex("attempts", "by_status", status);

    let remoteItems: AttemptRecord[] = [];
    if ((status === "ALL" || status === "IN_PROGRESS") && canUseBackend()) {
      const merged = await this.getInProgressAttempts();
      remoteItems = merged.filter((a) => a.id.startsWith(REMOTE_ATT_PREFIX));
    }

    const byId = new Map<string, AttemptRecord>();
    for (const item of list) byId.set(item.id, item);
    for (const item of remoteItems) byId.set(item.id, item);

    return [...byId.values()].sort((a, b) =>
      (b.submittedAt ?? b.startedAt).localeCompare(a.submittedAt ?? a.startedAt),
    );
  },

  async getAttemptProgress(attemptId: string) {
    if (attemptId.startsWith(REMOTE_ATT_PREFIX)) {
      const cached = remoteInProgressCache.get(attemptId);
      if (cached) return { attempt: cached, answers: [] };
      const fresh = await this.getInProgressAttempts();
      const found = fresh.find((a) => a.id === attemptId);
      return found ? { attempt: found, answers: [] } : null;
    }
    const attempt = await idbEngine.getById("attempts", attemptId);
    if (!attempt) return null;
    const answers = await idbEngine.getByIndex("attempt_answers", "by_attemptId", attemptId);
    answers.sort((a, b) => a.orderIndex - b.orderIndex);
    return { attempt, answers };
  },

  async startOrResumeAttempt(
    quizId: string,
    mode: QuizMode | "RETRY_WRONG" | "PROCTORED" = "PRACTICE",
    questionIdsFilter?: string[],
  ): Promise<QuizExamSessionDto> {
    const quiz = (await idbEngine.getById("quizzes", quizId)) ?? (await quizService.getQuizById(quizId));

    // Live Backend POST /api/v1/quizzes/{quizId}/attempts for numeric Backend quiz IDs
    if (/^\d+$/.test(quizId) && canUseBackend() && mode !== "RETRY_WRONG") {
      try {
        const backendMode = mode === "PRACTICE" ? "PRACTICE" : "MOD_EXAM";
        const dto = await apiFetch<BackendAttemptDto>(`/api/v1/quizzes/${quizId}/attempts`, {
          method: "POST",
          // Explicit forceNew: false avoids NPE in QuizPlayService.java:73 (req.forceNew().equals(true))
          body: JSON.stringify({ mode: backendMode, forceNew: false }),
        });

        const remoteAttId = `${REMOTE_ATT_PREFIX}${dto.attemptId}`;
        const remainingSeconds = dto.expiresAt
          ? Math.max(0, Math.floor((Date.parse(dto.expiresAt) - Date.now()) / 1000))
          : 0;
        const durationSeconds =
          dto.expiresAt && quiz ? Math.max(remainingSeconds, quiz.durationMinutes * 60) : remainingSeconds;

        const answers: Record<string, AttemptAnswerRecord> = {};
        const answerCache = new Map<string, string[]>();
        const questions: QuestionExamDto[] = dto.questions.map((q, idx) => {
          const qId = String(q.id);
          remoteQuestionQuizMap.set(qId, quizId);
          const selected = (q.selectedOptionIds ?? []).map(String);
          if (selected.length > 0) {
            answerCache.set(qId, selected);
            answers[qId] = {
              id: `${remoteAttId}_${qId}`,
              attemptId: remoteAttId,
              questionId: qId,
              orderIndex: idx + 1,
              selectedOptionIds: selected,
              answered: true,
              isBookmarked: remoteBookmarks.has(`${remoteAttId}_${qId}`),
              isCorrect: null,
              answeredAt: new Date().toISOString(),
            };
          }
          return {
            id: qId,
            orderIndex: idx + 1,
            content: q.content,
            type: q.type,
            difficulty: "MEDIUM",
            options: q.options.map((o, oIdx) => ({
              id: String(o.id),
              label: OPTION_LABELS[oIdx] ?? "D",
              content: o.content,
              orderIndex: oIdx + 1,
            })),
          };
        });

        const questionTypes: Record<string, QuestionType> = {};
        for (const q of dto.questions) {
          questionTypes[String(q.id)] = q.type;
        }
        const existingMeta = getRemoteMeta(remoteAttId);
        const startedAt = dto.resumed && existingMeta?.startedAt ? existingMeta.startedAt : new Date().toISOString();

        const quizTitle = quiz?.title ?? `Đề thi #${quizId}`;
        const subjectName = quiz?.subjectName ?? "EduQuiz";
        const attempt: AttemptRecord = {
          id: remoteAttId,
          quizId,
          quizTitle,
          subjectName,
          userId: "remote_user",
          mode,
          status: "IN_PROGRESS",
          startedAt,
          submittedAt: null,
          durationSeconds,
          remainingSeconds,
          answeredCount: answerCache.size,
          correctCount: null,
          totalCount: questions.length,
          score: null,
          totalScore: 10,
          dataSource: "BACKEND_SEEDER",
        };

        remoteAnswersCache.set(remoteAttId, answerCache);
        remoteInProgressCache.set(remoteAttId, attempt);
        saveRemoteMeta(remoteAttId, {
          quizId,
          quizTitle,
          subjectName,
          mode,
          startedAt,
          durationSeconds,
          remainingSeconds,
          questionTypes,
        });
        prefsStorage.setActiveAttemptPtr({
          attemptId: remoteAttId,
          quizId,
          currentQuestionIndex: 0,
          updatedAt: Date.now(),
        });

        return { attempt, questions, answers };
      } catch {
        // Fall through to IndexedDB fallback if Backend is unreachable
      }
    }

    if (!quiz) throw new Error("Không tìm thấy đề thi");

    let allQuestions = await idbEngine.getByIndex("questions", "by_quizId", quizId);
    allQuestions.sort((a, b) => a.orderIndex - b.orderIndex);
    if (allQuestions.length === 0) {
      allQuestions = (await idbEngine.getByIndex("questions", "by_quizId", "fig_quiz_math_thpt_2025")).sort(
        (a, b) => a.orderIndex - b.orderIndex,
      );
    }

    const activeQuestions =
      questionIdsFilter && questionIdsFilter.length > 0
        ? allQuestions.filter((q) => questionIdsFilter.includes(q.id))
        : allQuestions;

    let attempt: AttemptRecord | undefined;
    if (mode !== "RETRY_WRONG" && mode !== "PROCTORED") {
      const existingByQuiz = await idbEngine.getByIndex("attempts", "by_quizId", quizId);
      attempt = existingByQuiz.find((a) => a.status === "IN_PROGRESS");
    }

    if (!attempt) {
      const durationSeconds = mode === "RETRY_WRONG" ? 0 : quiz.durationMinutes * 60;
      attempt = {
        id: `att_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
        quizId: quiz.id,
        quizTitle: quiz.title,
        subjectName: quiz.subjectName,
        userId: "local_user",
        mode,
        status: "IN_PROGRESS",
        startedAt: new Date().toISOString(),
        submittedAt: null,
        durationSeconds,
        remainingSeconds: durationSeconds,
        answeredCount: 0,
        correctCount: null,
        totalCount: activeQuestions.length,
        score: null,
        totalScore: 10,
        dataSource: "USER_DYNAMIC",
      };
      await idbEngine.put("attempts", attempt);
    }

    const existingAnswers = await idbEngine.getByIndex("attempt_answers", "by_attemptId", attempt.id);
    const answerMap: Record<string, AttemptAnswerRecord> = {};
    for (const ans of existingAnswers) {
      answerMap[ans.questionId] = ans;
    }

    prefsStorage.setActiveAttemptPtr({
      attemptId: attempt.id,
      quizId: quiz.id,
      currentQuestionIndex: 0,
      updatedAt: Date.now(),
    });

    return {
      attempt,
      questions: activeQuestions.map(toExamDto),
      answers: answerMap,
    };
  },

  async saveAnswer(
    attemptId: string,
    questionId: string,
    selectedOptionIds: string[],
    remainingSeconds: number,
  ): Promise<AttemptAnswerRecord> {
    const remoteId = parseRemoteAttemptId(attemptId);
    if (remoteId !== null && canUseBackend()) {
      await apiFetchNoContent(`/api/v1/attempts/${remoteId}/answers`, {
        method: "PUT",
        body: JSON.stringify({
          answers: [{ questionId: Number(questionId), optionIds: selectedOptionIds.map(Number) }],
        }),
      });
      const map = remoteAnswersCache.get(attemptId) ?? new Map<string, string[]>();
      map.set(questionId, selectedOptionIds);
      remoteAnswersCache.set(attemptId, map);
      return {
        id: `${attemptId}_${questionId}`,
        attemptId,
        questionId,
        orderIndex: 1,
        selectedOptionIds,
        answered: selectedOptionIds.length > 0,
        isBookmarked: remoteBookmarks.has(`${attemptId}_${questionId}`),
        isCorrect: null,
        answeredAt: new Date().toISOString(),
      };
    }

    const attempt = await idbEngine.getById("attempts", attemptId);
    if (!attempt) throw new Error("Không tìm thấy phiên làm bài");
    if (attempt.status === "SUBMITTED") {
      throw new Error("Bài làm đã được nộp, không thể chỉnh sửa");
    }

    const answerId = `${attemptId}_${questionId}`;
    const existing = await idbEngine.getById("attempt_answers", answerId);
    const question = await idbEngine.getById("questions", questionId);

    const record: AttemptAnswerRecord = {
      id: answerId,
      attemptId,
      questionId,
      orderIndex: existing?.orderIndex ?? question?.orderIndex ?? 1,
      selectedOptionIds,
      answered: selectedOptionIds.length > 0,
      isBookmarked: existing?.isBookmarked ?? false,
      isCorrect: null,
      answeredAt: new Date().toISOString(),
    };
    await idbEngine.put("attempt_answers", record);

    const allAnswers = await idbEngine.getByIndex("attempt_answers", "by_attemptId", attemptId);
    const answeredCount = allAnswers.filter((a) => a.answered).length;
    await idbEngine.put("attempts", {
      ...attempt,
      answeredCount,
      remainingSeconds: Math.max(0, remainingSeconds),
    });

    return record;
  },

  async toggleBookmark(attemptId: string, questionId: string): Promise<boolean> {
    if (parseRemoteAttemptId(attemptId) !== null) {
      const key = `${attemptId}_${questionId}`;
      if (remoteBookmarks.has(key)) {
        remoteBookmarks.delete(key);
        return false;
      }
      remoteBookmarks.add(key);
      return true;
    }

    const answerId = `${attemptId}_${questionId}`;
    const existing = await idbEngine.getById("attempt_answers", answerId);
    const question = await idbEngine.getById("questions", questionId);
    const nextBookmarked = !(existing?.isBookmarked ?? false);

    await idbEngine.put("attempt_answers", {
      id: answerId,
      attemptId,
      questionId,
      orderIndex: existing?.orderIndex ?? question?.orderIndex ?? 1,
      selectedOptionIds: existing?.selectedOptionIds ?? [],
      answered: existing?.answered ?? false,
      isBookmarked: nextBookmarked,
      isCorrect: existing?.isCorrect ?? null,
      answeredAt: existing?.answeredAt ?? null,
    });
    return nextBookmarked;
  },

  async submitAttempt(attemptId: string, idempotencyKey: string): Promise<AttemptResultDto> {
    const cached = submittedIdempotencyCache.get(idempotencyKey);
    if (cached) return cached;

    const remoteId = parseRemoteAttemptId(attemptId);
    if (remoteId !== null && canUseBackend()) {
      const savedMap = remoteAnswersCache.get(attemptId);
      const answersPayload = savedMap
        ? [...savedMap.entries()].map(([qId, optIds]) => ({
            questionId: Number(qId),
            optionIds: optIds.map(Number),
          }))
        : undefined;

      const dto = await apiFetch<BackendResultDto>(`/api/v1/attempts/${remoteId}/submit`, {
        method: "POST",
        body: JSON.stringify(answersPayload ? { answers: answersPayload } : {}),
      });

      prefsStorage.clearActiveAttemptPtr();
      const inProg = remoteInProgressCache.get(attemptId);
      remoteInProgressCache.delete(attemptId);
      remoteAnswersCache.delete(attemptId);

      const submittedAt = new Date().toISOString();
      const meta = saveRemoteMeta(attemptId, {
        submittedAt,
        startedAt: getRemoteMeta(attemptId)?.startedAt ?? inProg?.startedAt ?? submittedAt,
      });

      const result = mapBackendResult(dto, attemptId, meta);
      // Persist real submitted Backend attempt summary locally so /history lists it until Backend adds GET /attempts/history
      try {
        await idbEngine.put("attempts", result.attempt);
      } catch {
        // Non-fatal in degraded storage mode
      }
      submittedIdempotencyCache.set(idempotencyKey, result);
      return result;
    }

    const attempt = await idbEngine.getById("attempts", attemptId);
    if (!attempt) throw new Error("Không tìm thấy bài làm");

    if (attempt.status === "SUBMITTED") {
      const existingResult = await this.getAttemptResult(attemptId);
      if (existingResult) {
        submittedIdempotencyCache.set(idempotencyKey, existingResult);
        return existingResult;
      }
    }

    let questions = await idbEngine.getByIndex("questions", "by_quizId", attempt.quizId);
    questions.sort((a, b) => a.orderIndex - b.orderIndex);
    if (questions.length === 0) {
      questions = (await idbEngine.getByIndex("questions", "by_quizId", "fig_quiz_math_thpt_2025")).sort(
        (a, b) => a.orderIndex - b.orderIndex,
      );
    }

    const answers = await idbEngine.getByIndex("attempt_answers", "by_attemptId", attemptId);
    const answerByQ = new Map(answers.map((a) => [a.questionId, a]));

    let correctCount = 0;
    let wrongCount = 0;
    let unansweredCount = 0;
    const reviewItems: AttemptReviewItemDto[] = [];

    for (const q of questions) {
      const ans = answerByQ.get(q.id);
      const selected = ans?.selectedOptionIds ?? [];
      const correctIds = q.options.filter((o) => o.isCorrect).map((o) => o.id);

      const isUnanswered = selected.length === 0;
      const isCorrect = !isUnanswered && isAnswerCorrect(selected, correctIds);

      if (isUnanswered) unansweredCount++;
      else if (isCorrect) correctCount++;
      else wrongCount++;

      if (ans) {
        await idbEngine.put("attempt_answers", { ...ans, isCorrect });
      }

      reviewItems.push({
        questionId: q.id,
        orderIndex: q.orderIndex,
        content: q.content,
        questionType: inferQuestionType(q.options, correctIds.length, q.type),
        options: q.options,
        selectedOptionIds: selected,
        isCorrect,
        isUnanswered,
        explanation: q.explanation,
      });
    }

    const total = Math.max(1, questions.length);
    const score = Math.round((correctCount / total) * 100) / 10;

    const updatedAttempt: AttemptRecord = {
      ...attempt,
      status: "SUBMITTED",
      submittedAt: new Date().toISOString(),
      answeredCount: total - unansweredCount,
      correctCount,
      totalCount: questions.length,
      score,
      totalScore: 10,
    };
    await idbEngine.put("attempts", updatedAttempt);
    prefsStorage.clearActiveAttemptPtr();

    const result: AttemptResultDto = {
      attempt: updatedAttempt,
      correctCount,
      wrongCount,
      unansweredCount,
      percentileBeat: Math.min(98, Math.max(15, Math.round(score * 9.5))),
      reviewItems,
    };

    submittedIdempotencyCache.set(idempotencyKey, result);
    return result;
  },

  async getAttemptResult(attemptId: string): Promise<AttemptResultDto | null> {
    const remoteId = parseRemoteAttemptId(attemptId);
    if (remoteId !== null && canUseBackend()) {
      try {
        const dto = await apiFetch<BackendResultDto>(`/api/v1/attempts/${remoteId}/result`);
        const cachedMeta = getRemoteMeta(attemptId);
        const storedAttempt = !cachedMeta?.quizId ? await idbEngine.getById("attempts", attemptId) : null;
        const mergedMeta: PersistedRemoteAttemptMeta | undefined =
          cachedMeta ??
          (storedAttempt
            ? {
                quizId: storedAttempt.quizId,
                quizTitle: storedAttempt.quizTitle,
                subjectName: storedAttempt.subjectName,
                mode: storedAttempt.mode,
                startedAt: storedAttempt.startedAt,
                submittedAt: storedAttempt.submittedAt,
                durationSeconds: storedAttempt.durationSeconds,
                remainingSeconds: storedAttempt.remainingSeconds,
              }
            : undefined);
        return mapBackendResult(dto, attemptId, mergedMeta);
      } catch {
        return null;
      }
    }

    const attempt = await idbEngine.getById("attempts", attemptId);
    if (!attempt || attempt.status !== "SUBMITTED") return null;

    let questions = await idbEngine.getByIndex("questions", "by_quizId", attempt.quizId);
    questions.sort((a, b) => a.orderIndex - b.orderIndex);
    if (questions.length === 0) {
      questions = (await idbEngine.getByIndex("questions", "by_quizId", "fig_quiz_math_thpt_2025")).sort(
        (a, b) => a.orderIndex - b.orderIndex,
      );
    }

    const answers = await idbEngine.getByIndex("attempt_answers", "by_attemptId", attemptId);
    const answerByQ = new Map(answers.map((a) => [a.questionId, a]));

    let correctCount = 0;
    let wrongCount = 0;
    let unansweredCount = 0;

    const reviewItems: AttemptReviewItemDto[] = questions.map((q) => {
      const selected = answerByQ.get(q.id)?.selectedOptionIds ?? [];
      const correctIds = q.options.filter((o) => o.isCorrect).map((o) => o.id);
      const isUnanswered = selected.length === 0;
      const isCorrect = !isUnanswered && isAnswerCorrect(selected, correctIds);

      if (isUnanswered) unansweredCount++;
      else if (isCorrect) correctCount++;
      else wrongCount++;

      return {
        questionId: q.id,
        orderIndex: q.orderIndex,
        content: q.content,
        questionType: inferQuestionType(q.options, correctIds.length, q.type),
        options: q.options,
        selectedOptionIds: selected,
        isCorrect,
        isUnanswered,
        explanation: q.explanation,
      };
    });

    return {
      attempt,
      correctCount,
      wrongCount,
      unansweredCount,
      percentileBeat: 0,
      reviewItems,
    };
  },

  async reportQuestionError(payload: CreateQuestionReportPayload): Promise<QuestionReportRecord> {
    const remoteQuizId = remoteQuestionQuizMap.get(payload.questionId);
    if (remoteQuizId && /^\d+$/.test(payload.questionId) && canUseBackend()) {
      await apiFetchNoContent(`/api/v1/quizzes/${remoteQuizId}/questions/${payload.questionId}/reports`, {
        method: "POST",
        body: JSON.stringify({
          reason: REASON_LABELS[payload.reason],
          note: payload.description?.trim() || null,
        }),
      });
    }

    const question = await idbEngine.getById("questions", payload.questionId);
    const id = `R${Math.floor(2050 + Math.random() * 8900)}`;
    const now = new Date();
    const formattedTime = `${String(now.getDate()).padStart(2, "0")}/${String(now.getMonth() + 1).padStart(2, "0")}/${now.getFullYear()} · ${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`;

    const report: QuestionReportRecord = {
      id,
      questionId: payload.questionId,
      questionCode: question?.code ?? `Q${payload.questionId}`,
      questionPreview: question?.content ?? "Câu hỏi từ Backend DB",
      subjectName: question?.subjectName ?? "Backend DB",
      levelCode: question?.levelCode ?? "THPT",
      reporterName: "Học viên EduQuiz",
      reason: payload.reason,
      reasonLabel: REASON_LABELS[payload.reason],
      description: payload.description?.trim() || REASON_LABELS[payload.reason],
      priority: payload.reason === "WRONG_ANSWER" ? "HIGH" : "NORMAL",
      status: "PENDING",
      createdAt: formattedTime,
      dataSource: remoteQuizId ? "BACKEND_SEEDER" : "USER_DYNAMIC",
      modifiedByUser: true,
    };
    await idbEngine.put("question_reports", report);
    return report;
  },
};
