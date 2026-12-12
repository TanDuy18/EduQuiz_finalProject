import { AnimatePresence, motion } from "framer-motion";
import { useEffect, type ReactNode } from "react";

interface ResponsiveModalOrSheetProps {
  open: boolean;
  title: string;
  subtitle?: string;
  onClose: () => void;
  children: ReactNode;
}

export default function ResponsiveModalOrSheet({
  open,
  title,
  subtitle,
  onClose,
  children,
}: ResponsiveModalOrSheetProps) {
  useEffect(() => {
    if (!open) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
    };
    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, [open, onClose]);

  return (
    <AnimatePresence>
      {open && (
        <motion.div
          className="eq-app-modal-backdrop"
          role="dialog"
          aria-modal="true"
          aria-label={title}
          onClick={onClose}
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.18 }}
        >
          <motion.div
            className="eq-app-sheet-panel"
            onClick={(e) => e.stopPropagation()}
            initial={{ opacity: 0, y: 18, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: 12, scale: 0.98 }}
            transition={{ duration: 0.2, ease: [0.22, 1, 0.36, 1] }}
          >
            <div
              style={{
                display: "flex",
                alignItems: "flex-start",
                justifyContent: "space-between",
                gap: 12,
                marginBottom: 16,
              }}
            >
              <div>
                <h3
                  style={{
                    margin: 0,
                    fontFamily: "var(--eq-font-heading)",
                    fontSize: 20,
                    fontWeight: "var(--eq-weight-bold)",
                    color: "var(--eq-text-primary)",
                  }}
                >
                  {title}
                </h3>
                {subtitle && (
                  <p style={{ margin: "4px 0 0", fontSize: 13, color: "var(--eq-text-muted)" }}>
                    {subtitle}
                  </p>
                )}
              </div>
              <button
                type="button"
                onClick={onClose}
                style={{
                  border: "none",
                  background: "transparent",
                  color: "var(--eq-primary-action)",
                  fontSize: 14,
                  fontWeight: 600,
                  padding: "4px 8px",
                }}
              >
                Đóng
              </button>
            </div>
            {children}
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}
