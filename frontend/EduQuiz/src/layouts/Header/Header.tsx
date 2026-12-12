import "./Header.css";
import { NavLink, useNavigate } from "react-router-dom";
import { Search } from "lucide-react";
import { useAuth } from "../../hooks/useAuth";
import Logo from "../../components/logo/Logo";

export default function Header() {
    const { user, logout, requireAuth } = useAuth();
    const navigate = useNavigate();

    return (
        <header className="eq-header">
            <Logo/>

            <nav className="eq-nav">
                <NavLink to="/" end>Trang chủ</NavLink>
                <NavLink to="/learn">Luyện tập</NavLink>
                <NavLink to="/history">Lịch sử</NavLink>
                <NavLink to="/school">Trường học</NavLink>
            </nav>

            <div className="eq-header-actions">
                <button
                    type="button"
                    className="eq-icon-btn"
                    aria-label="Tìm kiếm đề thi"
                    onClick={() => navigate("/learn")}
                >
                    <Search size={18} />
                </button>

                {user ? (
                    <>
                        {user.avatar && (
                            <img src={user.avatar} alt="" className="eq-header-avatar" />
                        )}
                        <span className="eq-header-name">{user.name}</span>
                        <button type="button" className="eq-btn-outline" onClick={logout}>
                            Đăng xuất
                        </button>
                    </>
                ) : (
                    <button type="button" className="eq-btn-outline" onClick={() => requireAuth()}>
                        Đăng nhập
                    </button>
                )}
            </div>
        </header>
    );
}
