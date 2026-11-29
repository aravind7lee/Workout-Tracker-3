import { BicepsFlexed } from "lucide-react";
import React, { useState, useEffect, useRef } from "react";
import logo from "../assets/logo.png";

const DURATION_MS = 850;

const LoadingScreen = ({ onLoadingComplete }) => {
  const [exiting, setExiting] = useState(false);
  const [hidden, setHidden] = useState(false);
  const pctRef = useRef(null);
  const barRef = useRef(null);
  const completedRef = useRef(false);

  useEffect(() => {
    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";

    const start = performance.now();
    let rafId = 0;
    let exitTimer = 0;
    let finishTimer = 0;

    const finish = () => {
      if (completedRef.current) return;
      completedRef.current = true;
      setExiting(true);
      document.body.style.overflow = prevOverflow || "";

      exitTimer = window.setTimeout(() => {
        setHidden(true);
        onLoadingComplete?.();
      }, 220);
    };

    const tick = (now) => {
      const elapsed = now - start;
      const raw = Math.min(1, elapsed / DURATION_MS);
      // Smooth easeOutCubic curve without React re-renders
      const eased = 1 - Math.pow(1 - raw, 3);
      const pct = Math.round(eased * 100);

      if (barRef.current) {
        barRef.current.style.transform = `scaleX(${eased})`;
      }
      if (pctRef.current) {
        pctRef.current.textContent = `${pct}%`;
      }

      if (raw < 1) {
        rafId = window.requestAnimationFrame(tick);
      } else {
        finishTimer = window.setTimeout(finish, 90);
      }
    };

    rafId = window.requestAnimationFrame(tick);

    return () => {
      window.cancelAnimationFrame(rafId);
      window.clearTimeout(exitTimer);
      window.clearTimeout(finishTimer);
      document.body.style.overflow = prevOverflow || "";
    };
  }, [onLoadingComplete]);

  if (hidden) return null;

  return (
    <div
      className={`loading-screen fixed inset-0 z-[99999] bg-[#070709] flex items-center justify-center transition-opacity duration-200 ease-out ${
        exiting ? "opacity-0 pointer-events-none" : "opacity-100"
      }`}
      style={{ willChange: "opacity", contain: "layout style paint" }}
    >
      <div
        className="absolute inset-0 pointer-events-none"
        style={{
          background:
            "radial-gradient(circle at 50% 45%, #19191d 0%, #070709 75%)",
        }}
      />

      <div
        className={`relative z-10 text-center px-6 transition-transform duration-200 ease-out ${
          exiting ? "scale-95" : "scale-100"
        }`}
      >
        {/* Logo */}
        <div className="relative mb-8">
          <div
            className="w-28 h-28 mx-auto rounded-full flex items-center justify-center"
            style={{
              background:
                "radial-gradient(circle, rgba(220,38,38,0.16) 0%, transparent 72%)",
            }}
          >
            <img
              src={logo}
              alt="GrindX Logo"
              className="w-24 h-24 sm:w-28 sm:h-28 mx-auto object-contain loader-logo-pulse"
              loading="eager"
              decoding="async"
            />
          </div>
        </div>

        {/* Title */}
        <div className="mb-7">
          <h1 className="text-3xl sm:text-4xl font-black tracking-wider text-white mb-1.5">
            WORKOUT TRACKER
          </h1>
          <div className="text-[11px] text-zinc-400 font-bold tracking-[0.22em] uppercase">
            ELITE FITNESS SYSTEM
          </div>
        </div>

        {/* GPU-composited scaleX progress bar (zero layout reflow) */}
        <div className="w-72 sm:w-80 mx-auto mb-5">
          <div className="relative h-1.5 w-full rounded-full bg-zinc-900 overflow-hidden border border-white/5">
            <div
              ref={barRef}
              className="h-full w-full origin-left rounded-full"
              style={{
                transform: "scaleX(0)",
                willChange: "transform",
                background:
                  "linear-gradient(90deg, #dc2626 0%, #ef4444 45%, #ffffff 100%)",
              }}
            />
          </div>

          <div className="flex justify-center items-center mt-4">
            <span
              ref={pctRef}
              className="text-2xl font-black font-mono tabular-nums text-white"
            >
              0%
            </span>
          </div>
        </div>

        {/* Pure CSS GPU-composited equalizer bars (scaleY only) */}
        <div className="flex justify-center items-end gap-1.5 h-7" aria-hidden="true">
          {[0, 1, 2, 3, 4, 5, 6].map((i) => (
            <div
              key={i}
              className="w-1 h-7 rounded-full bg-white/85 origin-bottom loader-eq-bar"
              style={{ animationDelay: `${i * 0.08}s` }}
            />
          ))}
        </div>

        {/* Status badge */}
        <div className="mt-8">
          <div className="inline-flex items-center gap-2 px-4 py-2 rounded-full border border-zinc-800 bg-zinc-950/90">
            <span className="w-1.5 h-1.5 rounded-full bg-red-500" />
            <span className="text-[10px] font-black tracking-[0.2em] uppercase text-zinc-400 inline-flex items-center gap-1.5">
              <BicepsFlexed className="w-3.5 h-3.5 text-red-500" />
              LOADING GRIND X
            </span>
          </div>
        </div>
      </div>

      <style>{`
        @keyframes loader-eq {
          0%, 100% { transform: scaleY(0.25); opacity: 0.45; }
          50% { transform: scaleY(1); opacity: 1; }
        }
        @keyframes loader-logo {
          0%, 100% { transform: scale(0.96); }
          50% { transform: scale(1.03); }
        }
        .loader-eq-bar {
          will-change: transform, opacity;
          animation: loader-eq 0.72s ease-in-out infinite;
        }
        .loader-logo-pulse {
          will-change: transform;
          animation: loader-logo 1.4s ease-in-out infinite;
        }
      `}</style>
    </div>
  );
};

export default LoadingScreen;
