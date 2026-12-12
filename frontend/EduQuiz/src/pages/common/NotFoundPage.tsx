import { ArrowLeft, BookOpen, Clock, Compass, Home } from "lucide-react";
import { Link, useLocation, useNavigate } from "react-router-dom";

export default function NotFoundPage() {
  const location = useLocation();
  const navigate = useNavigate();

  return (
    <div style={{ maxWidth: 640, margin: "28px auto", textAlign: "center" }}>
      <section className="eq-app-user-card" style={{ padding: "40px 28px" }}>
        <div
          style={{
            width: 64,
            height: 64,
            borderRadius: "var(--eq-radius-full)",
            background: "var(--eq-bg-surface-soft)",
            color: "var(--eq-primary-admin)",
            display: "inline-flex",
            alignItems: "center",
            justifyContent: "center",
            marginBottom: 16,
          }}
        >
          <Compass size={32} />
        </div>

        <div
          style={{
            fontFamily: "var(--eq-font-heading)",
            fontSize: 44,
            fontWeight: 800,
            color: "var(--eq-primary-admin)",
            lineHeight: 1.05,
            marginBottom: 8,
          }}
        >
          404
        </div>

        <h1
          style={{
            margin: "0 0 8px",
            fontFamily: "var(--eq-font-heading)",
            fontSize: 22,
            fontWeight: 700,
            color: "var(--eq-text-primary)",
          }}
        >
          Không tìm thấy trang bạn yêu cầu
        </h1>

        <p style={{ margin: "0 0 24px", fontSize: 14, color: "var(--eq-text-muted)", lineHeight: 1.6 }}>
          Đường dẫn <code>{location.pathname}</code> không tồn tại hoặc đã được chuyển sang địa chỉ mới.
        </p>

        <div style={{ display: "flex", flexWrap: "wrap", justifyContent: "center", gap: 10 }}>
          <button
            type="button"
            className="eq-app-btn-secondary"
            onClick={() => navigate(-1)}
          >
            <ArrowLeft size={16} />
            <span>Quay lại</span>
          </button>

          <Link
            to="/learn"
            className="eq-app-btn-primary"
            style={{ textDecoration: "none", background: "var(--eq-primary-action)" }}
          >
            <BookOpen size={16} />
            <span>Luyện tập ngay</span>
          </Link>

          <Link to="/history" className="eq-app-btn-secondary" style={{ textDecoration: "none" }}>
            <Clock size={16} />
            <span>Lịch sử làm bài</span>
          </Link>

          <Link to="/" className="eq-app-btn-secondary" style={{ textDecoration: "none" }}>
            <Home size={16} />
            <span>Trang chủ</span>
          </Link>
        </div>
      </section>
    </div>
  );
}
