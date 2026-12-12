import { motion } from "framer-motion";
import {
  AlertCircle,
  Award,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Clock,
  Eye,
  Play,
  RefreshCw,
  Timer,
  TrendingUp,
} from "lucide-react";
import { useEffect, useMemo, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { attemptService } from "../../services/attemptService";
import type { AttemptRecord, AttemptStatus } from "../../types/attempt";
import {
  computeAccuracyPercent,
  computeCompletionSeconds,
  formatDateTimeVi,
  formatDurationVi,
} from "../../utils/quizGrading";

const HISTORY_PAGE_SIZE = 8;

/** Attempt History & Summary KPIs (/history) */
export default function HistoryListPage() {
  const navigate = useNavigate();
  const [filter, setFilter] = useState<AttemptStatus | "ALL">("ALL");
  const [page, setPage] = useState(1);
  const [attempts, setAttempts] = useState<AttemptRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [reloadNonce, setReloadNonce] = useState(0);

  useEffect(() => {
    let active = true;

    const load = async () => {
      setLoading(true);
      setError(null);
      try {
        const list = await attemptService.getAttemptHistory("ALL");
        if (!active) return;
        setAttempts(list);
      } catch (err) {
        if (!active) return;
        setError(
          err instanceof Error ? err.message : "Không thể tải lịch sử làm bài. Vui lòng thử lại.",
        );
      } finally {
        if (active) setLoading(false);
      }
    };

    void load();
    return () => {
      active = false;
    };
  }, [reloadNonce]);

  const stats = useMemo(() => {
    const completed = attempts.filter(
      (a) => (a.status === "SUBMITTED" || a.status === "EXPIRED") && typeof a.score === "number",
    );
    const inProgressCount = attempts.filter((a) => a.status === "IN_PROGRESS").length;
    const avgScore =
      completed.length > 0
        ? completed.reduce((sum, a) => sum + (a.score ?? 0), 0) / completed.length
        : 0;
    const bestScore =
      completed.length > 0 ? Math.max(...completed.map((a) => a.score ?? 0)) : 0;
    return {
      total: attempts.length,
      inProgressCount,
      avgScore,
      bestScore,
    };
  }, [attempts]);

  const filteredAttempts = useMemo(() => {
    if (filter === "ALL") return attempts;
    if (filter === "SUBMITTED") {
      return attempts.filter((a) => a.status === "SUBMITTED" || a.status === "EXPIRED");
    }
    return attempts.filter((a) => a.status === filter);
  }, [attempts, filter]);

  const totalPages = Math.max(1, Math.ceil(filteredAttempts.length / HISTORY_PAGE_SIZE));
  const safePage = Math.min(page, totalPages);
  const visibleAttempts = useMemo(() => {
    const start = (safePage - 1) * HISTORY_PAGE_SIZE;
    return filteredAttempts.slice(start, start + HISTORY_PAGE_SIZE);
  }, [filteredAttempts, safePage]);

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
      <div>
        <h1 style={{ margin: 0, fontFamily: "var(--eq-font-heading)", fontSize: "var(--eq-text-screen-title)" }}>
          Lịch sử làm bài
        </h1>
        <p style={{ margin: "4px 0 0", fontSize: 14, color: "var(--eq-text-muted)" }}>
          Theo dõi tiến độ các bài thi đang làm dở và kết quả luyện tập của bạn
        </p>
      </div>

      {/* Summary KPI Strip */}
      <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(150px, 1fr))", gap: 12 }}>
        {[
          {
            label: "Tổng lượt thi",
            value: String(stats.total),
            color: "var(--eq-primary-admin)",
            icon: <CheckCircle2 size={18} />,
          },
          {
            label: "Đang làm dở",
            value: String(stats.inProgressCount),
            color: "var(--eq-status-warning-admin)",
            icon: <Clock size={18} />,
          },
          {
            label: "Điểm trung bình",
            value: `${stats.avgScore.toFixed(1)}/10`,
            color: "var(--eq-primary-quiz)",
            icon: <TrendingUp size={18} />,
          },
          {
            label: "Điểm cao nhất",
            value: `${stats.bestScore.toFixed(1)}/10`,
            color: "var(--eq-status-success-border)",
            icon: <Award size={18} />,
          },
        ].map((kpi, idx) => (
          <motion.div
            key={kpi.label}
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.2, delay: idx * 0.04 }}
            className="eq-app-user-card"
            style={{ padding: 16 }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 8, color: kpi.color, marginBottom: 6 }}>
              {kpi.icon}
              <span style={{ fontSize: 12, fontWeight: 600 }}>{kpi.label}</span>
            </div>
            <div style={{ fontFamily: "var(--eq-font-heading)", fontSize: 24, fontWeight: 800 }}>
              {kpi.value}
            </div>
          </motion.div>
        ))}
      </div>

      {/* Filter Tabs */}
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
        {(
          [
            { key: "ALL", label: `Tất cả (${attempts.length})` },
            { key: "IN_PROGRESS", label: `Đang làm dở (${stats.inProgressCount})` },
            {
              key: "SUBMITTED",
              label: `Đã hoàn thành (${attempts.length - stats.inProgressCount})`,
            },
          ] as const
        ).map((tab) => (
          <button
            key={tab.key}
            type="button"
            onClick={() => {
              setFilter(tab.key);
              setPage(1);
            }}
            style={{
              border: filter === tab.key ? "none" : "1px solid var(--eq-border-user-card)",
              borderRadius: "var(--eq-radius-full)",
              padding: "7px 14px",
              fontSize: 13,
              fontWeight: 600,
              background: filter === tab.key ? "var(--eq-primary-admin)" : "var(--eq-bg-surface)",
              color: filter === tab.key ? "#fff" : "var(--eq-text-secondary)",
            }}
          >
            {tab.label}
          </button>
        ))}
      </div>

      {/* Attempt Cards */}
      {loading ? (
        <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <div className="eq-app-skeleton" style={{ height: 108 }} />
          <div className="eq-app-skeleton" style={{ height: 108 }} />
          <div className="eq-app-skeleton" style={{ height: 108 }} />
        </div>
      ) : error ? (
        <div className="eq-app-user-card" style={{ padding: "36px 24px", textAlign: "center" }}>
          <AlertCircle size={32} color="var(--eq-status-danger-border)" style={{ marginBottom: 10 }} />
          <h3 style={{ margin: "0 0 8px" }}>Không thể tải lịch sử làm bài</h3>
          <p style={{ margin: "0 0 18px", fontSize: 14, color: "var(--eq-text-muted)" }}>{error}</p>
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
      ) : visibleAttempts.length === 0 ? (
        <div className="eq-app-user-card" style={{ padding: "36px 24px", textAlign: "center" }}>
          <h3 style={{ margin: "0 0 8px" }}>Chưa có lịch sử làm bài</h3>
          <p style={{ margin: "0 0 18px", fontSize: 14, color: "var(--eq-text-muted)" }}>
            Chọn một đề thi để bắt đầu luyện tập và lưu kết quả tự động.
          </p>
          <Link to="/learn" className="eq-app-btn-primary" style={{ textDecoration: "none", background: "var(--eq-primary-action)" }}>
            Khám phá đề luyện tập
          </Link>
        </div>
      ) : (
        <>
          <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
            {visibleAttempts.map((att, idx) => {
              const isInProgress = att.status === "IN_PROGRESS";
              const isExpired = att.status === "EXPIRED";
              const pct = Math.min(100, Math.round((att.answeredCount / Math.max(1, att.totalCount)) * 100));
              const accuracyPct = computeAccuracyPercent(att.correctCount ?? 0, att.totalCount);
              const durationSec = computeCompletionSeconds(att);

              return (
                <motion.article
                  key={att.id}
                  initial={{ opacity: 0, y: 8 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ duration: 0.2, delay: Math.min(idx * 0.03, 0.2) }}
                  className="eq-app-user-card eq-app-card-interactive"
                  style={{
                    padding: "16px 18px",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    gap: 16,
                    flexWrap: "wrap",
                  }}
                >
                  <div style={{ flex: 1, minWidth: 220 }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 6, flexWrap: "wrap" }}>
                      <span
                        className="eq-app-badge-pill"
                        style={{ background: "var(--eq-bg-surface-soft)", color: "var(--eq-primary-action)" }}
                      >
                        {att.subjectName}
                      </span>
                      <span
                        className="eq-app-badge-pill"
                        style={{
                          background: isInProgress
                            ? "#fff4db"
                            : isExpired
                              ? "var(--eq-status-danger-bg)"
                              : "var(--eq-status-success-bg)",
                          color: isInProgress
                            ? "var(--eq-status-warning-text)"
                            : isExpired
                              ? "var(--eq-status-danger-text)"
                              : "var(--eq-status-success-text)",
                        }}
                      >
                        {isInProgress ? "Đang làm dở" : isExpired ? "Hết giờ" : "Đã nộp bài"}
                      </span>
                      <span style={{ fontSize: 12, color: "var(--eq-text-muted)" }}>
                        {formatDateTimeVi(att.submittedAt ?? att.startedAt)}
                      </span>
                    </div>

                    <h3 style={{ margin: "0 0 8px", fontFamily: "var(--eq-font-heading)", fontSize: 16 }}>
                      {att.quizTitle}
                    </h3>

                    {isInProgress ? (
                      <div style={{ maxWidth: 340 }}>
                        <div style={{ display: "flex", justifyContent: "space-between", fontSize: 12, marginBottom: 4 }}>
                          <span style={{ color: "var(--eq-text-muted)" }}>
                            Đã trả lời {att.answeredCount}/{att.totalCount} câu
                          </span>
                          <strong style={{ color: "var(--eq-primary-progress)" }}>{pct}%</strong>
                        </div>
                        <div
                          style={{
                            height: 7,
                            borderRadius: 99,
                            background: "var(--eq-bg-progress-track)",
                            overflow: "hidden",
                          }}
                        >
                          <div
                            style={{
                              height: "100%",
                              width: `${pct}%`,
                              background: "var(--eq-primary-progress)",
                              transition: "width 0.25s ease",
                            }}
                          />
                        </div>
                      </div>
                    ) : (
                      <div
                        style={{
                          display: "flex",
                          alignItems: "center",
                          gap: 12,
                          flexWrap: "wrap",
                          fontSize: 13,
                          color: "var(--eq-text-secondary)",
                        }}
                      >
                        <span>
                          Điểm:{" "}
                          <strong style={{ color: "var(--eq-primary-quiz)", fontSize: 15 }}>
                            {(att.score ?? 0).toFixed(1)}/10
                          </strong>
                        </span>
                        <span>·</span>
                        <span>
                          {att.correctCount ?? 0}/{att.totalCount} câu đúng ({accuracyPct}%)
                        </span>
                        {durationSec !== null && (
                          <>
                            <span>·</span>
                            <span style={{ display: "inline-flex", alignItems: "center", gap: 4 }}>
                              <Timer size={13} />
                              {formatDurationVi(durationSec)}
                            </span>
                          </>
                        )}
                      </div>
                    )}
                  </div>

                  <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                    {isInProgress ? (
                      <>
                        <button
                          type="button"
                          className="eq-app-btn-secondary"
                          style={{ height: 38, padding: "0 12px", fontSize: 13 }}
                          onClick={() => navigate(`/history/${att.id}`)}
                        >
                          <Eye size={15} />
                          <span>Chi tiết</span>
                        </button>
                        <button
                          type="button"
                          className="eq-app-btn-primary"
                          style={{ height: 38, padding: "0 14px", fontSize: 13, background: "var(--eq-primary-quiz)" }}
                          onClick={() => navigate(`/quiz/${att.quizId}`)}
                        >
                          <Play size={14} fill="currentColor" />
                          <span>Tiếp tục làm</span>
                        </button>
                      </>
                    ) : (
                      <>
                        <button
                          type="button"
                          className="eq-app-btn-secondary"
                          style={{ height: 38, padding: "0 12px", fontSize: 13 }}
                          onClick={() => navigate(`/result/${att.id}/review`)}
                        >
                          <span>Xem đáp án</span>
                        </button>
                        <button
                          type="button"
                          className="eq-app-btn-primary"
                          style={{ height: 38, padding: "0 14px", fontSize: 13, background: "var(--eq-primary-action)" }}
                          onClick={() => navigate(`/result/${att.id}`)}
                        >
                          <span>Xem kết quả</span>
                        </button>
                      </>
                    )}
                  </div>
                </motion.article>
              );
            })}
          </div>

          {totalPages > 1 && (
            <nav
              aria-label="Phân trang lịch sử"
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 12,
                paddingTop: 12,
                borderTop: "1px solid var(--eq-border-user-card)",
              }}
            >
              <button
                type="button"
                className="eq-app-btn-secondary"
                style={{ height: 38, padding: "0 14px", fontSize: 13 }}
                disabled={safePage <= 1}
                onClick={() => setPage((p) => Math.max(1, p - 1))}
              >
                <ChevronLeft size={16} />
                <span>Trang trước</span>
              </button>

              <span style={{ fontSize: 13, fontWeight: 600, color: "var(--eq-text-secondary)" }}>
                Trang {safePage} / {totalPages}
              </span>

              <button
                type="button"
                className="eq-app-btn-secondary"
                style={{ height: 38, padding: "0 14px", fontSize: 13 }}
                disabled={safePage >= totalPages}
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
  );
}
