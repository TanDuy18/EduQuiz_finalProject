import type { PaginatedResponse } from "../types/pagination";
import type {
  CreateQuizPayload,
  EducationLevelCode,
  EducationLevelDto,
  QuestionRecord,
  QuizFilterParams,
  QuizRecord,
  QuizStatus,
  QuizVisibility,
  SubjectDto,
} from "../types/quiz";
import { apiFetch, tokenStore } from "../utils/api";
import type { IQuizService } from "./contracts/IQuizService";
import { BACKEND_EDUCATION_LEVELS } from "./data/backendSeederMirror";
import { FIGMA_SUBJECTS_24 } from "./data/figmaReferenceCatalog";
import { idbEngine } from "./storage/indexedDbEngine";

type BackendSubjectGroup =
  | "TOAN"
  | "NGU_VAN"
  | "HOA_HOC"
  | "VAT_LY"
  | "NGOAI_NGU"
  | "LICH_SU"
  | "DIA_LI"
  | "CNTT"
  | "SINH_HOC";

interface BackendQuizSummaryDto {
  id: number;
  title: string;
  subject: string;
  level: string;
  questionCount: number;
  durationMinutes: number;
  rating: number;
  ratingCount: number;
  plays: number;
  popular: boolean;
  visibility: QuizVisibility;
  status: QuizStatus;
}

interface BackendQuizPageResponse {
  content: BackendQuizSummaryDto[];
  page: number;
  size: number;
  totalElements: number;
  totalPages: number;
}

const SAVED_REMOTE_KEY = "eq_saved_remote_quiz_ids";
const remoteQuizCache = new Map<string, QuizRecord>();

function readSavedRemoteIds(): Set<string> {
  try {
    const raw = localStorage.getItem(SAVED_REMOTE_KEY);
    if (!raw) return new Set();
    return new Set(JSON.parse(raw) as string[]);
  } catch {
    return new Set();
  }
}

function writeSavedRemoteIds(ids: Set<string>): void {
  try {
    localStorage.setItem(SAVED_REMOTE_KEY, JSON.stringify([...ids]));
  } catch {
    // Ignore storage errors
  }
}

const SUBJECT_ID_TO_GROUP: Record<string, BackendSubjectGroup> = {
  sub_math: "TOAN",
  sub_advanced_math: "TOAN",
  sub_probability: "TOAN",
  sub_literature: "NGU_VAN",
  sub_chemistry: "HOA_HOC",
  sub_physics: "VAT_LY",
  sub_english: "NGOAI_NGU",
  sub_foreign_lang: "NGOAI_NGU",
  sub_japanese: "NGOAI_NGU",
  sub_chinese: "NGOAI_NGU",
  sub_history: "LICH_SU",
  sub_party_history: "LICH_SU",
  sub_geography: "DIA_LI",
  sub_informatics: "CNTT",
  sub_programming: "CNTT",
  sub_biology: "SINH_HOC",
};

function mapBackendLevelCode(levelName: string): EducationLevelCode {
  const s = levelName.toLowerCase();
  if (s.includes("đại học") || s.includes("dai hoc") || s.includes("university")) return "UNIVERSITY";
  if (s.includes("thcs")) return "THCS";
  return "THPT";
}

function mapBackendSubjectId(subjectName: string): string {
  const s = subjectName.toLowerCase();
  if (s.includes("toán cao cấp")) return "sub_advanced_math";
  if (s.includes("toán")) return "sub_math";
  if (s.includes("văn")) return "sub_literature";
  if (s.includes("hóa") || s.includes("hoá")) return "sub_chemistry";
  if (s.includes("lý") || s.includes("lí")) return "sub_physics";
  if (s.includes("anh")) return "sub_english";
  if (s.includes("ngoại ngữ")) return "sub_foreign_lang";
  if (s.includes("sử")) return "sub_history";
  if (s.includes("địa")) return "sub_geography";
  if (s.includes("tin") || s.includes("lập trình") || s.includes("cntt")) return "sub_informatics";
  if (s.includes("sinh")) return "sub_biology";
  return "sub_math";
}

function formatCompactCount(n: number): string {
  if (n >= 1000) {
    return `${(n / 1000).toFixed(1).replace(".", ",")}k`;
  }
  return String(n);
}

function mapBackendQuizDto(dto: BackendQuizSummaryDto, savedIds: Set<string>): QuizRecord {
  const id = String(dto.id);
  const record: QuizRecord = {
    id,
    title: dto.title,
    description: `Bộ đề ${dto.subject} (${dto.level}) đồng bộ từ Backend EduQuiz.`,
    subjectId: mapBackendSubjectId(dto.subject),
    subjectName: dto.subject,
    levelCode: mapBackendLevelCode(dto.level),
    durationMinutes: dto.durationMinutes,
    questionCount: dto.questionCount,
    difficulty: "MEDIUM",
    difficultyLabel: "Chuẩn",
    rating: dto.rating,
    ratingCountLabel: formatCompactCount(dto.ratingCount),
    attemptCountLabel: formatCompactCount(dto.plays),
    isPopular: dto.popular,
    isHot: dto.popular,
    isSaved: savedIds.has(id),
    quizVisibility: dto.visibility ?? "PUBLIC",
    quizStatus: dto.status ?? "PUBLISHED",
    createdBy: "EduQuiz Backend",
    updatedAt: new Date().toISOString(),
    dataSource: "BACKEND_SEEDER",
  };
  remoteQuizCache.set(id, record);
  return record;
}

function canCallBackendQuizzes(): boolean {
  return Boolean(tokenStore.get()) && import.meta.env.VITE_USE_MOCK !== "true";
}

function paginate<T>(items: T[], page: number, size: number): PaginatedResponse<T> {
  const safeSize = Math.max(1, size);
  const safePage = Math.max(1, page);
  const totalElements = items.length;
  const totalPages = Math.max(1, Math.ceil(totalElements / safeSize));
  const start = (safePage - 1) * safeSize;
  return {
    items: items.slice(start, start + safeSize),
    totalElements,
    totalPages,
    page: safePage,
    size: safeSize,
  };
}

export const quizService: IQuizService = {
  async getEducationLevels(): Promise<EducationLevelDto[]> {
    return BACKEND_EDUCATION_LEVELS;
  },

  async getSubjects(levelCode?: EducationLevelCode): Promise<SubjectDto[]> {
    if (!levelCode) return FIGMA_SUBJECTS_24;
    if (levelCode === "UNIVERSITY") {
      return FIGMA_SUBJECTS_24.filter(
        (s) => s.levelCode === "UNIVERSITY" || s.id === "sub_chemistry" || s.id === "sub_physics",
      );
    }
    return FIGMA_SUBJECTS_24.filter((s) => s.levelCode === "THPT");
  },

  async getQuizzes(params: QuizFilterParams): Promise<PaginatedResponse<QuizRecord>> {
    // Live Backend GET /api/v1/quizzes when authenticated (gracefully falls back to IndexedDB if offline/401)
    if (canCallBackendQuizzes() && !params.onlyMine && !params.onlySaved) {
      try {
        const query = new URLSearchParams();
        query.set("page", String(Math.max(0, params.page - 1)));
        query.set("size", String(Math.min(10, Math.max(1, params.size))));
        if (params.search?.trim()) {
          query.set("q", params.search.trim());
        }
        if (params.subjectIds && params.subjectIds.length === 1) {
          const group = SUBJECT_ID_TO_GROUP[params.subjectIds[0]];
          if (group) query.set("subject", group);
        }

        const remote = await apiFetch<BackendQuizPageResponse>(`/api/v1/quizzes?${query.toString()}`);
        const savedIds = readSavedRemoteIds();
        let mapped = remote.content.map((dto) => mapBackendQuizDto(dto, savedIds));

        if (params.onlyPopular) {
          mapped = mapped.filter((q) => q.isPopular);
        }
        if (params.levelCode) {
          const byLevel = mapped.filter((q) => q.levelCode === params.levelCode);
          if (byLevel.length > 0) mapped = byLevel;
        }

        if (mapped.length > 0 || remote.totalElements > 0) {
          return {
            items: mapped,
            totalElements: remote.totalElements,
            totalPages: Math.max(1, remote.totalPages),
            page: remote.page + 1,
            size: remote.size,
          };
        }
      } catch {
        // Fallback smoothly to IndexedDB when Backend is offline or unauthorized
      }
    }

    const all = await idbEngine.getAll("quizzes");
    const savedRemoteIds = readSavedRemoteIds();
    const remoteSavedList = params.onlySaved
      ? [...remoteQuizCache.values()].filter((r) => savedRemoteIds.has(r.id))
      : [];
    const combined = [...remoteSavedList, ...all];
    const q = (params.search ?? "").trim().toLowerCase();

    const filtered = combined.filter((item) => {
      if (params.onlyMine) {
        if (item.createdBy !== "current_user") return false;
      } else if (item.quizVisibility === "ASSIGNED") {
        return false;
      } else if (!params.quizStatus && item.quizStatus !== "PUBLISHED") {
        return false;
      }

      if (params.levelCode && !params.onlyMine && item.levelCode !== params.levelCode) {
        return false;
      }
      if (params.subjectIds && params.subjectIds.length > 0 && !params.subjectIds.includes(item.subjectId)) {
        return false;
      }
      if (params.topicTag && params.topicTag !== "Tất cả" && item.topicTag !== params.topicTag) {
        return false;
      }
      if (params.difficulty && params.difficulty !== "MIXED" && item.difficulty !== params.difficulty) {
        return false;
      }
      if (params.quizStatus && item.quizStatus !== params.quizStatus) {
        return false;
      }
      if (params.onlyPopular && !item.isPopular) {
        return false;
      }
      if (params.onlySaved && !item.isSaved) {
        return false;
      }
      if (q) {
        const hay = `${item.title} ${item.subjectName} ${item.topicTag ?? ""} ${item.description}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    filtered.sort((a, b) => b.updatedAt.localeCompare(a.updatedAt));
    return paginate(filtered, params.page, params.size);
  },

  async getQuizById(quizId: string): Promise<QuizRecord | null> {
    if (/^\d+$/.test(quizId) && canCallBackendQuizzes()) {
      try {
        const dto = await apiFetch<BackendQuizSummaryDto>(`/api/v1/quizzes/${quizId}`);
        return mapBackendQuizDto(dto, readSavedRemoteIds());
      } catch {
        const cached = remoteQuizCache.get(quizId);
        if (cached) return cached;
      }
    }
    return idbEngine.getById("quizzes", quizId);
  },

  async getQuestionsForEditor(quizId: string): Promise<QuestionRecord[]> {
    const list = await idbEngine.getByIndex("questions", "by_quizId", quizId);
    return list.sort((a, b) => a.orderIndex - b.orderIndex);
  },

  async createQuiz(payload: CreateQuizPayload): Promise<QuizRecord> {
    const quizId = `usr_quiz_${Date.now()}`;
    const diffLabelMap = { EASY: "Dễ", MEDIUM: "Vừa", HARD: "Khó", MIXED: "Trộn" } as const;
    const quiz: QuizRecord = {
      id: quizId,
      title: payload.title.trim() || "Đề thi tự tạo",
      description: payload.description?.trim() || `Bộ đề ${payload.subjectName} tự soạn.`,
      subjectId: payload.subjectId,
      subjectName: payload.subjectName,
      levelCode: payload.levelCode,
      topicTag: payload.topicTag,
      durationMinutes: payload.durationMinutes,
      questionCount: payload.questions.length || payload.targetQuestionCount,
      difficulty: payload.difficulty,
      difficultyLabel: diffLabelMap[payload.difficulty],
      rating: 0,
      ratingCountLabel: "0",
      attemptCountLabel: "0",
      quizVisibility: "PRIVATE",
      quizStatus: payload.quizStatus,
      createdBy: "current_user",
      updatedAt: new Date().toISOString(),
      dataSource: "USER_DYNAMIC",
      modifiedByUser: true,
    };

    await idbEngine.put("quizzes", quiz);

    for (let i = 0; i < payload.questions.length; i++) {
      const q = payload.questions[i];
      const qId = `${quizId}_q_${i + 1}`;
      await idbEngine.put("questions", {
        ...q,
        id: qId,
        code: `U${String(Date.now()).slice(-4)}_${i + 1}`,
        quizId,
        orderIndex: i + 1,
        options: q.options.map((opt, idx) => ({
          ...opt,
          id: `${qId}_opt_${idx + 1}`,
          orderIndex: idx + 1,
        })),
        dataSource: "USER_DYNAMIC",
        modifiedByUser: true,
      });
    }

    return quiz;
  },

  async updateQuiz(quizId: string, payload: Partial<CreateQuizPayload>): Promise<QuizRecord> {
    const existing = await idbEngine.getById("quizzes", quizId);
    if (!existing) throw new Error("Không tìm thấy đề thi");

    const updated: QuizRecord = {
      ...existing,
      title: payload.title ?? existing.title,
      description: payload.description ?? existing.description,
      subjectId: payload.subjectId ?? existing.subjectId,
      subjectName: payload.subjectName ?? existing.subjectName,
      levelCode: payload.levelCode ?? existing.levelCode,
      topicTag: payload.topicTag ?? existing.topicTag,
      durationMinutes: payload.durationMinutes ?? existing.durationMinutes,
      difficulty: payload.difficulty ?? existing.difficulty,
      quizStatus: payload.quizStatus ?? existing.quizStatus,
      questionCount: payload.questions ? payload.questions.length : existing.questionCount,
      updatedAt: new Date().toISOString(),
      modifiedByUser: true,
    };
    await idbEngine.put("quizzes", updated);

    if (payload.questions) {
      const oldQs = await idbEngine.getByIndex("questions", "by_quizId", quizId);
      for (const oldQ of oldQs) {
        await idbEngine.remove("questions", oldQ.id);
      }
      for (let i = 0; i < payload.questions.length; i++) {
        const q = payload.questions[i];
        const qId = `${quizId}_q_${i + 1}`;
        await idbEngine.put("questions", {
          ...q,
          id: qId,
          quizId,
          orderIndex: i + 1,
          options: q.options.map((opt, idx) => ({
            ...opt,
            id: `${qId}_opt_${idx + 1}`,
            orderIndex: idx + 1,
          })),
          dataSource: "USER_DYNAMIC",
          modifiedByUser: true,
        });
      }
    }

    return updated;
  },

  async deleteQuiz(quizId: string): Promise<void> {
    const qs = await idbEngine.getByIndex("questions", "by_quizId", quizId);
    for (const q of qs) {
      await idbEngine.remove("questions", q.id);
    }
    await idbEngine.remove("quizzes", quizId);
  },

  async toggleSaveQuiz(quizId: string): Promise<boolean> {
    const existing = await idbEngine.getById("quizzes", quizId);
    if (!existing) {
      const savedIds = readSavedRemoteIds();
      const nextSaved = !savedIds.has(quizId);
      if (nextSaved) savedIds.add(quizId);
      else savedIds.delete(quizId);
      writeSavedRemoteIds(savedIds);
      const cached = remoteQuizCache.get(quizId);
      if (cached) remoteQuizCache.set(quizId, { ...cached, isSaved: nextSaved });
      return nextSaved;
    }
    const nextSaved = !existing.isSaved;
    await idbEngine.put("quizzes", {
      ...existing,
      isSaved: nextSaved,
      modifiedByUser: true,
    });
    return nextSaved;
  },
};
