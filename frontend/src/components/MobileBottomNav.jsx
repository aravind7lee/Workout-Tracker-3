import React from "react";
import { NavLink, useLocation } from "react-router-dom";
import { Home, Play, BookOpen, Utensils, LayoutDashboard } from "lucide-react";
import { motion } from "framer-motion";

export default function MobileBottomNav() {
  const location = useLocation();

  // Hide bottom nav during an active workout session to maximize gym screen space
  if (location.pathname === "/workout-session" || location.pathname === "/active-workout") {
    return null;
  }

  const links = [
    { to: "/", label: "Home", icon: Home },
    { to: "/dashboard", label: "Dashboard", icon: LayoutDashboard },
    { to: "/library", label: "Library", icon: BookOpen },
    { to: "/start-workout", label: "Workout", icon: Play },
    { to: "/nutrition", label: "Nutrition", icon: Utensils },
  ];

  return (
    <nav
      aria-label="Mobile Navigation Bar"
      className="md:hidden fixed bottom-4 left-1/2 -translate-x-1/2 z-50 w-[94%] max-w-[420px] bg-[#0c0c0e]/[0.96] border border-white/10 rounded-[28px] p-1.5 shadow-[0_14px_34px_rgba(0,0,0,0.85)]"
      style={{ willChange: "transform", contain: "layout style" }}
    >
      <div className="flex items-center justify-around w-full">
        {links.map((link) => {
          const Icon = link.icon;
          const isActive = location.pathname === link.to;

          return (
            <NavLink
              key={link.to}
              to={link.to}
              className="relative flex-1 flex flex-col items-center justify-center h-[52px] py-1 px-1 group no-underline hover:no-underline focus:outline-none select-none"
              style={{ WebkitTapHighlightColor: "transparent", textDecoration: "none" }}
            >
              {isActive && (
                <motion.div
                  layoutId="active-nav-pill"
                  className="absolute inset-0 bg-white/[0.12] rounded-2xl border border-white/20"
                  transition={{ type: "spring", stiffness: 520, damping: 36 }}
                />
              )}

              <div className="relative z-10 flex flex-col items-center justify-center w-full h-full">
                <Icon
                  className={`w-[20px] h-[20px] mb-1 transition-transform duration-150 ${
                    isActive
                      ? "text-white stroke-[2.2] scale-105"
                      : "text-neutral-400 stroke-[1.8]"
                  }`}
                />
                <span
                  className={`text-[10px] tracking-tight transition-colors duration-150 no-underline border-none leading-none ${
                    isActive ? "text-white font-semibold" : "text-neutral-400 font-medium"
                  }`}
                  style={{ textDecoration: "none" }}
                >
                  {link.label}
                </span>
              </div>
            </NavLink>
          );
        })}
      </div>
    </nav>
  );
}
