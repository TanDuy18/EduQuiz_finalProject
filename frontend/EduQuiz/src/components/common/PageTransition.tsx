import { AnimatePresence, motion, useReducedMotion } from "framer-motion";
import type { ReactNode } from "react";
import { useLocation } from "react-router-dom";

interface PageTransitionProps {
  children: ReactNode;
}

const EASE_OUT: [number, number, number, number] = [0.22, 1, 0.36, 1];

/**
 * Lightweight GPU-composited route transition (opacity + subtle Y slide, plus gentle scale on Result pages).
 * Duration 200ms, automatically respects prefers-reduced-motion via MotionConfig and useReducedMotion.
 */
export default function PageTransition({ children }: PageTransitionProps) {
  const location = useLocation();
  const prefersReduced = useReducedMotion();
  const isResultRoute =
    location.pathname.startsWith("/result/") || location.pathname.startsWith("/quiz/result/");

  if (prefersReduced) {
    return <>{children}</>;
  }

  return (
    <AnimatePresence mode="wait" initial={false}>
      <motion.div
        key={location.pathname}
        initial={{
          opacity: 0,
          y: 10,
          scale: isResultRoute ? 0.985 : 1,
        }}
        animate={{
          opacity: 1,
          y: 0,
          scale: 1,
        }}
        exit={{
          opacity: 0,
          y: -6,
        }}
        transition={{
          duration: 0.2,
          ease: EASE_OUT,
        }}
        style={{ willChange: "transform, opacity" }}
      >
        {children}
      </motion.div>
    </AnimatePresence>
  );
}
