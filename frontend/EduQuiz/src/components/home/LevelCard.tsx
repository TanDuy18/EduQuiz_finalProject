import type { LucideIcon } from "lucide-react";
import { ChevronRight } from "lucide-react";

interface LevelCardProps {
    icon: LucideIcon;
    iconColor: string;
    colorClass: "green" | "violet" | "blue";
    title: string;
    subtitle: string;
    onClick?: () => void;
}
export default function LevelCard({
    icon: Icon,
    iconColor,
    colorClass,
    title,
    subtitle,
    onClick,
}: LevelCardProps) {
    return (
        <div
            className="eq-level-card"
            role={onClick ? "button" : undefined}
            tabIndex={onClick ? 0 : undefined}
            onClick={onClick}
            onKeyDown={(e) => {
                if (onClick && (e.key === "Enter" || e.key === " ")) {
                    e.preventDefault();
                    onClick();
                }
            }}
        >
            <div className={`eq-level-icon ${colorClass}`}>
                <Icon size={30} color={iconColor} />
            </div>
            <div className="eq-level-text">
                <div className="eq-level-title">{title}</div>
                <div className="eq-level-subtitle">{subtitle}</div>
            </div>
            <ChevronRight size={22} color="#64748b" />
        </div>
    );
}
