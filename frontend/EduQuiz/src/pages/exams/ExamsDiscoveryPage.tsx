import { motion } from "framer-motion";
import { AlertCircle, ChevronLeft, ChevronRight, Plus, RefreshCw, Search, X } from "lucide-react";
import { useEffect, useMemo, useState } from "react";
import { Link, useLocation, useNavigate, useParams, useSearchParams } from "react-router-dom";
import iconFilterSettings from "../../assets/figma/icon-filter-settings.png";
import SegmentedSelector from "../../components/common/SegmentedSelector";
import SubjectChip from "../../components/common/SubjectChip";
import ExamCard from "../../components/exam/ExamCard";
import ExamFilterSheet, { type ExamFilterState } from "../../components/exam/ExamFilterSheet";
import SubjectPickerModal from "../../components/exam/SubjectPickerModal";
import { useUserPreferences } from "../../context/UserPreferencesContext";
import { useDebounce } from "../../hooks/useDebounce";
import { attemptService } from "../../services/attemptService";
import { quizService } from "../../services/quizService";
import type { AttemptRecord } from "../../types/attempt";
import type { Difficulty, EducationLevelCode, QuizRecord, SubjectDto } from "../../types/quiz";

const PAGE_SIZE = 10; // Matches Backend QuizService.MAX_PAGE_SIZE = 10

const DIFFICULTY_OPTIONS: { label: string; value: Difficulty | "ALL" }[] = [
  { label: "Tất cả", value: "ALL" },
  { label: "Dễ", value: "EASY" },
  { label: "Vừa", value: "MEDIUM" },
  { label: "Khó", value: "HARD" },
];

const LEVEL_OPTIONS: { label: string; value: EducationLevelCode | "ALL" }[] = [
  { label: "Tất cả cấp", value: "ALL" },
  { label: "THCS", value: "THCS" },
  { label: "THPT", value: "THPT" },
  { label: "Đại học", value: "UNIVERSITY" },
];

function parseLevelParam(raw: string | null): EducationLevelCode | "ALL" | null {
  if (raw === "THCS" || raw === "THPT" || raw === "UNIVERSITY" || raw === "ALL") return raw;
  return null;
}

/**
 * Unified Responsive Practice & Exam Discovery Page (/learn, /exam, /exams).
 * Connects live GET /api/v1/quizzes (search, subject, pagination) with level filter, loading, empty & error states.
 */
export default function ExamsDiscoveryPage() {
  const { subjectId: routeSubjectId } = useParams<{ subjectId?: string }>();
  const [searchParams] = useSearchParams();
  const location = useLocation();
  const { selectedLevel, setSelectedLevel } = useUserPreferences();
  const navigate = useNavigate();

  const initialSubject = routeSubjectId || searchParams.get("subject");
  const initialPopular = searchParams.get("popular") === "true";
  const initialQuery = searchParams.get("q") ?? "";
  const initialLevel = parseLevelParam(searchParams.get("level")) ?? selectedLevel;

  const [allSubjects, setAllSubjects] = useState<SubjectDto[]>([]);
  const [quizzes, setQuizzes] = useState<QuizRecord[]>([]);
  const [inProgress, setInProgress] = useState<AttemptRecord[]>([]);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [totalElements, setTotalElements] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [reloadNonce, setReloadNonce] = useState(0);
  const [searchInput, setSearchInput] = useState(initialQuery);
  const debouncedSearch = useDebounce(searchInput, 300);

  const [levelFilter, setLevelFilter] = useState<EducationLevelCode | "ALL">(initialLevel);
  const [filter, setFilter] = useState<ExamFilterState>(() => ({
    subjectIds: initialSubject ? [initialSubject] : [],
    examType: initialPopular ? "POPULAR" : "ALL",
    difficulty: "ALL",
  }));

  const [filterOpen, setFilterOpen] = useState(false);
  const [pickerOpen, setPickerOpen] = useState(false);

  // Keep query params synchronized when arriving from Home / Category links
  const paramSub = routeSubjectId || searchParams.get("subject");
  const paramQ = searchParams.get("q");
  const paramLevel = parseLevelParam(searchParams.get("level"));

  useEffect(() => {
    let cancelled = false;
    queueMicrotask(() => {
      if (cancelled) return;
      if (paramSub) {
        setFilter((prev) => ({ ...prev, subjectIds: [paramSub] }));
        setPage(1);
      }
      if (paramQ !== null) {
        setSearchInput(paramQ);
        setPage(1);
      }
      if (paramLevel) {
        setLevelFilter(paramLevel);
        if (paramLevel !== "ALL") setSelectedLevel(paramLevel);
        setPage(1);
      }
    });
    return () => {
      cancelled = true;
    };
  }, [paramSub, paramQ, paramLevel, setSelectedLevel]);

  useEffect(() => {
    let active = true;
    void quizService
      .getSubjects()
      .then((list) => {
        if (active) setAllSubjects(list);
      })
      .catch(() => {
        // Subject catalog fallback handled gracefully
      });
    return () => {
      active = false;
    };
  }, []);

  useEffect(() => {
    let active = true;

    const load = async () => {
      setLoading(true);
      setError(null);

      const onlyPopular = filter.examType === "POPULAR" ? true : undefined;
      const topicTag =
        filter.examType === "MOCK"
          ? "Đề thi thử"
          : filter.examType === "TOPIC"
            ? "Chuyên đề"
            : undefined;

      try {
        const [res, attempts] = await Promise.all([
          quizService.getQuizzes({
            page,
            size: PAGE_SIZE,
            search: debouncedSearch,
            levelCode: levelFilter === "ALL" ? undefined : levelFilter,
            subjectIds: filter.subjectIds.length > 0 ? filter.subjectIds : undefined,
            difficulty: filter.difficulty === "ALL" ? undefined : filter.difficulty,
            onlyPopular,
            topicTag,
          }),
          attemptService.getInProgressAttempts().catch(() => [] as AttemptRecord[]),
        ]);
        if (!active) return;
        setQuizzes(res.items);
        setTotalPages(Math.max(1, res.totalPages));
        setTotalElements(res.totalElements);
        setInProgress(attempts);
      } catch (err) {
        if (!active) return;
        setError(
          err instanceof Error ? err.message : "Không thể tải danh sách đề thi. Vui lòng thử lại.",
        );
      } finally {
        if (active) setLoading(false);
      }
    };

    void load();
    return () => {
      active = false;
    };
  }, [debouncedSearch, levelFilter, filter, page, reloadNonce]);

  const progressByQuizId = useMemo(() => {
    const map = new Map<string, number>();
    for (const att of inProgress) {
      const pct = Math.min(100, Math.round((att.answeredCount / Math.max(1, att.totalCount)) * 100));
      map.set(att.quizId, pct);
    }
    return map;
  }, [inProgress]);

  const effectiveLevelForChips = levelFilter === "ALL" ? selectedLevel : levelFilter;
  const quickSubjects = useMemo(() => {
    if (effectiveLevelForChips === "UNIVERSITY") {
      return allSubjects
        .filter(
          (s) => s.levelCode === "UNIVERSITY" || s.id === "sub_chemistry" || s.id === "sub_physics",
        )
        .slice(0, 6);
    }
    return allSubjects.filter((s) => s.levelCode === "THPT").slice(0, 6);
  }, [allSubjects, effectiveLevelForChips]);

  const selectedSubjects = useMemo(
    () => allSubjects.filter((s) => filter.subjectIds.includes(s.id)),
    [allSubjects, filter.subjectIds],
  );

  const hasActiveFilters =
    filter.subjectIds.length > 0 ||
    filter.examType !== "ALL" ||
    filter.difficulty !== "ALL" ||
    levelFilter !== "ALL" ||
    debouncedSearch.trim().length > 0;

  const isLearnRoute = location.pathname.startsWith("/learn");
  const pageHeading =
    selectedSubjects.length === 1
      ? `${isLearnRoute ? "Luyện tập" : "Đề thi"} ${selectedSubjects[0].name}`
      : isLearnRoute
        ? "Luyện tập"
        : "Đề thi";

  const activeLevelLabel =
    levelFilter === "ALL"
      ? "tất cả cấp học"
      : levelFilter === "UNIVERSITY"
        ? "Đại học"
        : levelFilter;

  const toggleQuickSubject = (id: string) => {
    setPage(1);
    setFilter((prev) => ({
      ...prev,
      subjectIds: prev.subjectIds.includes(id)
        ? prev.subjectIds.filter((x) => x !== id)
        : [id],
    }));
  };

  const resetAllFilters = () => {
    setSearchInput("");
    setLevelFilter("ALL");
    setPage(1);
    setFilter({ subjectIds: [], examType: "ALL", difficulty: "ALL" });
  };

  const handleSelectLevel = (next: EducationLevelCode | "ALL") => {
    setLevelFilter(next);
    if (next !== "ALL") setSelectedLevel(next);
    setPage(1);
  };

  return (
    <div>
      {/* Header Row */}
      <div
        style={{
          display: "flex",
          alignItems: "flex-start",
          justifyContent: "space-between",
          gap: 12,
          marginBottom: 16,
          flexWrap: "wrap",
        }}
      >
        <div>
          <h1
            style={{
              margin: 0,
              fontFamily: "var(--eq-font-heading)",
              fontSize: "var(--eq-text-screen-title)",
              fontWeight: "var(--eq-weight-extrabold)",
              color: "var(--eq-text-black)",
              lineHeight: 1.2,
            }}
          >
            {pageHeading}
          </h1>
          <p style={{ margin: "4px 0 0", fontSize: 15, color: "var(--eq-text-body-dark)" }}>
            Chọn đề phù hợp cho {activeLevelLabel} · {totalElements} đề khả dụng
          </p>
        </div>

        <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
          <Link
            to="/my-quizzes"
            style={{
              fontSize: 14,
              fontWeight: 600,
              color: "var(--eq-primary-link-strong)",
              textDecoration: "none",
            }}
          >
            Đề của tôi
          </Link>

          <button
            type="button"
            className="eq-app-btn-primary"
            style={{
              height: 40,
              padding: "0 16px",
              fontSize: 14,
              background: "var(--eq-primary-create)",
              borderRadius: "var(--eq-radius-cta)",
            }}
            onClick={() => navigate("/create-quiz")}
          >
            <Plus size={17} />
            <span>Tạo Quiz</span>
          </button>
        </div>
      </div>

      {/* Search + Mobile Filter Trigger */}
      <div style={{ display: "flex", gap: 10, marginBottom: 14 }}>
        <div className="eq-app-search-box" style={{ flex: 1 }}>
          <Search size={19} color="var(--eq-text-muted)" />
          <input
            type="text"
            value={searchInput}
            onChange={(e) => {
              setSearchInput(e.target.value);
              setPage(1);
            }}
            placeholder="Tìm kiếm đề thi, môn học, chuyên đề..."
          />
          {searchInput && (
            <button
              type="button"
              aria-label="Xóa từ khóa"
              onClick={() => {
                setSearchInput("");
                setPage(1);
              }}
              style={{ border: "none", background: "transparent", color: "var(--eq-text-muted)", padding: 4 }}
            >
              <X size={16} />
            </button>
          )}
        </div>

        <button
          type="button"
          aria-label="Mở bộ lọc"
          onClick={() => setFilterOpen(true)}
          style={{
            width: 52,
            height: 52,
            borderRadius: "var(--eq-radius-sm)",
            border: "1px solid var(--eq-border-user-card)",
            background: "var(--eq-bg-surface)",
            boxShadow: "var(--eq-shadow-user-card)",
            display: "inline-flex",
            alignItems: "center",
            justifyContent: "center",
            flexShrink: 0,
          }}
        >
          <img src={iconFilterSettings} alt="" width={22} height={22} />
        </button>
      </div>

      {/* Education Level Pills */}
      <div style={{ display: "flex", gap: 8, overflowX: "auto", paddingBottom: 8, marginBottom: 6 }}>
        {LEVEL_OPTIONS.map((lv) => {
          const active = levelFilter === lv.value;
          return (
            <button
              key={lv.value}
              type="button"
              onClick={() => handleSelectLevel(lv.value)}
              style={{
                border: active ? "none" : "1px solid var(--eq-border-user-card)",
                borderRadius: "var(--eq-radius-full)",
                padding: "6px 14px",
                fontSize: 12,
                fontWeight: 600,
                whiteSpace: "nowrap",
                background: active ? "var(--eq-primary-admin)" : "var(--eq-bg-surface)",
                color: active ? "#fff" : "var(--eq-text-secondary)",
                transition: "background-color 0.15s ease, color 0.15s ease",
              }}
            >
              {lv.label}
            </button>
          );
        })}
      </div>

      {/* Horizontal Subject Chips Row */}
      <div style={{ display: "flex", gap: 8, overflowX: "auto", paddingBottom: 10, marginBottom: 14 }}>
        <SubjectChip
          label="Tất cả môn"
          selected={filter.subjectIds.length === 0}
          onClick={() => {
            setPage(1);
            setFilter((prev) => ({ ...prev, subjectIds: [] }));
          }}
        />
        {quickSubjects.map((sub) => (
          <SubjectChip
            key={sub.id}
            label={sub.name}
            tone={sub.colorKey}
            selected={filter.subjectIds.includes(sub.id)}
            onClick={() => toggleQuickSubject(sub.id)}
          />
        ))}
        <SubjectChip label="+ Môn khác" tone="other" onClick={() => setPickerOpen(true)} />
      </div>

      {/* Active Filter Tags */}
      {hasActiveFilters && (
        <div
          style={{
            display: "flex",
            alignItems: "center",
            flexWrap: "wrap",
            gap: 8,
            marginBottom: 16,
            padding: "10px 12px",
            background: "var(--eq-bg-surface-soft)",
            borderRadius: "var(--eq-radius-lg)",
          }}
        >
          <span style={{ fontSize: 12, fontWeight: 600, color: "var(--eq-text-secondary)" }}>
            Đang lọc ({totalElements} đề):
          </span>

          {levelFilter !== "ALL" && (
            <button
              type="button"
              onClick={() => handleSelectLevel("ALL")}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 4,
                border: "none",
                borderRadius: 99,
                padding: "4px 10px",
                background: "#fff",
                color: "var(--eq-primary-action)",
                fontSize: 12,
                fontWeight: 600,
              }}
            >
              <span>Cấp: {levelFilter === "UNIVERSITY" ? "Đại học" : levelFilter}</span>
              <X size={13} />
            </button>
          )}

          {selectedSubjects.map((s) => (
            <button
              key={s.id}
              type="button"
              onClick={() => {
                setPage(1);
                setFilter((prev) => ({
                  ...prev,
                  subjectIds: prev.subjectIds.filter((id) => id !== s.id),
                }));
              }}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 4,
                border: "none",
                borderRadius: 99,
                padding: "4px 10px",
                background: "#fff",
                color: "var(--eq-primary-action)",
                fontSize: 12,
                fontWeight: 600,
              }}
            >
              <span>{s.name}</span>
              <X size={13} />
            </button>
          ))}

          {filter.examType !== "ALL" && (
            <button
              type="button"
              onClick={() => {
                setPage(1);
                setFilter((prev) => ({ ...prev, examType: "ALL" }));
              }}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 4,
                border: "none",
                borderRadius: 99,
                padding: "4px 10px",
                background: "#fff",
                color: "var(--eq-primary-action)",
                fontSize: 12,
                fontWeight: 600,
              }}
            >
              <span>
                {filter.examType === "POPULAR"
                  ? "Phổ biến"
                  : filter.examType === "MOCK"
                    ? "Đề thi thử"
                    : "Theo chuyên đề"}
              </span>
              <X size={13} />
            </button>
          )}

          {filter.difficulty !== "ALL" && (
            <button
              type="button"
              onClick={() => {
                setPage(1);
                setFilter((prev) => ({ ...prev, difficulty: "ALL" }));
              }}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 4,
                border: "none",
                borderRadius: 99,
                padding: "4px 10px",
                background: "#fff",
                color: "var(--eq-primary-action)",
                fontSize: 12,
                fontWeight: 600,
              }}
            >
              <span>Độ khó: {filter.difficulty}</span>
              <X size={13} />
            </button>
          )}

          <button
            type="button"
            onClick={resetAllFilters}
            style={{
              marginLeft: "auto",
              border: "none",
              background: "transparent",
              color: "var(--eq-status-danger-border)",
              fontSize: 12,
              fontWeight: 700,
            }}
          >
            Xóa lọc
          </button>
        </div>
      )}

      {/* Main Responsive Area: Desktop Filter Aside + 2-col Exam Cards Grid */}
      <div className="eq-app-exams-layout">
        <aside className="eq-app-desktop-filter-aside">
          <div
            className="eq-app-user-card"
            style={{
              padding: 16,
              display: "flex",
              flexDirection: "column",
              gap: 16,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <strong style={{ fontSize: 15 }}>Bộ lọc nhanh</strong>
              {hasActiveFilters && (
                <button
                  type="button"
                  onClick={resetAllFilters}
                  style={{ border: "none", background: "transparent", color: "var(--eq-primary-action)", fontSize: 12, fontWeight: 600 }}
                >
                  Đặt lại
                </button>
              )}
            </div>

            <div>
              <div style={{ fontSize: 13, fontWeight: 600, marginBottom: 8 }}>Loại đề</div>
              <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
                {(
                  [
                    { key: "ALL", label: "Tất cả đề thi" },
                    { key: "POPULAR", label: "Đề phổ biến" },
                    { key: "MOCK", label: "Đề thi thử" },
                    { key: "TOPIC", label: "Theo chuyên đề" },
                  ] as const
                ).map((item) => (
                  <button
                    key={item.key}
                    type="button"
                    onClick={() => {
                      setPage(1);
                      setFilter((prev) => ({ ...prev, examType: item.key }));
                    }}
                    style={{
                      textAlign: "left",
                      padding: "8px 12px",
                      borderRadius: "var(--eq-radius-md)",
                      border: "none",
                      background: filter.examType === item.key ? "var(--eq-bg-surface-soft)" : "transparent",
                      color: filter.examType === item.key ? "var(--eq-primary-admin)" : "var(--eq-text-secondary)",
                      fontWeight: filter.examType === item.key ? 700 : 500,
                      fontSize: 13,
                    }}
                  >
                    {item.label}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <div style={{ fontSize: 13, fontWeight: 600, marginBottom: 8 }}>Độ khó</div>
              <SegmentedSelector
                ariaLabel="Độ khó"
                options={DIFFICULTY_OPTIONS}
                value={filter.difficulty}
                onChange={(difficulty) => {
                  setPage(1);
                  setFilter((prev) => ({ ...prev, difficulty }));
                }}
              />
            </div>

            <button
              type="button"
              className="eq-app-btn-secondary"
              style={{ width: "100%", height: 38, fontSize: 13 }}
              onClick={() => setPickerOpen(true)}
            >
              Chọn từ 24 môn học
            </button>
          </div>
        </aside>

        <div>
          {loading ? (
            <div className="eq-app-exams-grid">
              {Array.from({ length: 6 }).map((_, i) => (
                <div key={i} className="eq-app-skeleton" style={{ height: 112 }} />
              ))}
            </div>
          ) : error ? (
            <div className="eq-app-user-card" style={{ padding: "36px 24px", textAlign: "center" }}>
              <AlertCircle size={32} color="var(--eq-status-danger-border)" style={{ marginBottom: 10 }} />
              <h3 style={{ margin: "0 0 8px", fontFamily: "var(--eq-font-heading)", fontSize: 18 }}>
                Không thể tải danh sách đề thi
              </h3>
              <p style={{ margin: "0 0 18px", fontSize: 14, color: "var(--eq-text-muted)" }}>
                {error}
              </p>
              <button
                type="button"
                className="eq-app-btn-primary"
                style={{ background: "var(--eq-primary-action)" }}
                onClick={() => setReloadNonce((n) => n + 1)}
              >
                <RefreshCw size={16} />
                <span>Thử tải lại</span>
              </button>
            </div>
          ) : quizzes.length === 0 ? (
            <div
              className="eq-app-user-card"
              style={{
                padding: "40px 24px",
                textAlign: "center",
              }}
            >
              <h3 style={{ margin: "0 0 8px", fontFamily: "var(--eq-font-heading)", fontSize: 18 }}>
                Không tìm thấy đề thi phù hợp
              </h3>
              <p style={{ margin: "0 0 18px", fontSize: 14, color: "var(--eq-text-muted)" }}>
                Hãy thử đổi môn học, cấp học, giảm điều kiện lọc hoặc tự tạo một bộ đề mới.
              </p>
              <button
                type="button"
                className="eq-app-btn-primary"
                style={{ background: "var(--eq-primary-action)" }}
                onClick={resetAllFilters}
              >
                Xóa bộ lọc
              </button>
            </div>
          ) : (
            <>
              <div className="eq-app-exams-grid">
                {quizzes.map((quiz, idx) => (
                  <motion.div
                    key={quiz.id}
                    initial={{ opacity: 0, y: 8 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{ duration: 0.2, delay: Math.min(idx * 0.03, 0.24) }}
                  >
                    <ExamCard
                      quiz={quiz}
                      progressPercent={progressByQuizId.get(quiz.id)}
                    />
                  </motion.div>
                ))}
              </div>

              {totalPages > 1 && (
                <nav
                  aria-label="Phân trang đề thi"
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    gap: 12,
                    marginTop: 22,
                    paddingTop: 14,
                    borderTop: "1px solid var(--eq-border-user-card)",
                  }}
                >
                  <button
                    type="button"
                    className="eq-app-btn-secondary"
                    style={{ height: 38, padding: "0 14px", fontSize: 13 }}
                    disabled={page <= 1}
                    onClick={() => setPage((p) => Math.max(1, p - 1))}
                  >
                    <ChevronLeft size={16} />
                    <span>Trang trước</span>
                  </button>

                  <span style={{ fontSize: 13, fontWeight: 600, color: "var(--eq-text-secondary)" }}>
                    Trang {page} / {totalPages}
                  </span>

                  <button
                    type="button"
                    className="eq-app-btn-secondary"
                    style={{ height: 38, padding: "0 14px", fontSize: 13 }}
                    disabled={page >= totalPages}
                    onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
                  >
                    <span>Trang sau</span>
                    <ChevronRight size={16} />
                  </button>
                </nav>
              )}
            </>
          )}
        </div>
      </div>

      <ExamFilterSheet
        open={filterOpen}
        subjects={allSubjects}
        value={filter}
        onApply={(next) => {
          setPage(1);
          setFilter(next);
        }}
        onOpenAllSubjects={() => setPickerOpen(true)}
        onClose={() => setFilterOpen(false)}
      />

      <SubjectPickerModal
        open={pickerOpen}
        subjects={allSubjects}
        selectedIds={filter.subjectIds}
        onApply={(subjectIds) => {
          setPage(1);
          setFilter((prev) => ({ ...prev, subjectIds }));
        }}
        onClose={() => setPickerOpen(false)}
      />
    </div>
  );
}
