# Workout Tracker - AI Agent Instructions

This document is the permanent instruction manual for any AI agent interacting with this project. Read this before modifying any code.

## 1. Golden Rules
- **Do not assume:** Never assume planned features are already implemented. Always verify by reading the actual source code.
- **No blind refactoring:** Do not refactor existing code unless explicitly requested by the user. If you see messy code that works, leave it alone unless asked to clean it.
- **Preserve existing functionality:** Ensure your changes do not break the current workflows, especially the core workout session and authentication flows.
- **Read before writing:** If asked to modify a feature, read the relevant frontend pages (in `frontend/src/pages/`) and backend routes/controllers (in `backend/routes/` and `backend/models/`) first.

## 2. Project Overview
- **Stack:** MERN (MongoDB, Express, React, Node.js)
- **Frontend Tooling:** Vite, Tailwind CSS, React Router v6, Axios, Framer Motion, Recharts/Chart.js
- **Backend Tooling:** Express, Mongoose, JWT, Cloudinary

## 3. Safety & DB Rules
- Do not run destructive database commands (drop, deleteMany) unless absolutely necessary and explicitly requested.
- If writing new MongoDB models, follow the existing schema style and include timestamps.
- Ensure all API endpoints meant for users use the appropriate authentication middleware.

## 4. Development Workflow
- **Frontend:** Runs on port 5173 (usually via `npm run dev`).
- **Backend:** Runs on port 5000 (usually via `npm start` or `npm run dev` with nodemon).
- Test UI changes by verifying Tailwind class additions don't break existing layouts.
- Be aware of the `utils/comprehensiveErrorHandler.js` and other global error handlers in the frontend that might suppress some console logs.

## 5. UI/UX Rules
- Use `lucide-react` for icons. Do not introduce new icon libraries unless asked.
- Stick to the existing Tailwind theme colors (dark mode dominant, bg-gray-800/900, text-white/gray-300).
- Keep animations subtle using Framer Motion (`framer-motion`) or basic Tailwind transitions.

## 6. Project Context
For a detailed breakdown of the existing architecture, database models, and API routes, always refer to `skill.md`.

## 7. Flutter tracking acceptance checks

- Verify that launch, tab switching, and loading a workout plan leave the workout clock idle. Verify that adding or loading an exercise enables Start workout and that a successful save resets the clock.
- Verify that the cardio recorder stays idle until started. Exercise Start, Pause, Resume, Discard, and Finish with motion and location access granted and denied. Paused movement must add neither steps nor GPS distance. Reopening an interrupted recording must show it paused.
- Check goal updates, exact active duration and route persistence, offline saving, and compatibility with prior records. Check narrow and large phones, tablet, dark and light mode, and large text.
- Run Flutter analysis and tests. Report checks that require a physical device separately from automated results. When an APK-free delivery is requested, skip both the local APK build and the GitHub Actions APK workflow.

## 8. Flutter design acceptance checks

- Verify the route hierarchy and responsive layouts in both themes against the supplied references. Check home, routines and programs, workout setup and recording, exercise search and filters, progress, history list and calendar, profile, onboarding, authentication, and the supporting routes.
- Exercise the real controls and inspect empty, offline, loading, retry, and completed states. Preserve users' saved workouts, routines, profiles, and preferences.
- Report the screens and interactions that were verified. When an exact visual match is requested, document any missing design assets and any differences that could be measured from the supplied reference.

## 9. Floating navigation and screen completion

- Keep floating navigation transparent around its pill. Use the measured dock inset in each tab's scroll content or action area. Verify that the last item can scroll fully above the raised center button, including when the system gesture inset is present.
- Verify Home, Nutrition, Profile, Settings, and Activity History through their actual routes in light and dark themes at narrow phone, large phone, and tablet widths with enlarged text. Check the keyboard in editable forms, the Day and Week selection states, and populated and empty history.
- Run Flutter analysis and tests before marking the work complete. Report the checks performed and any device or environment limits.

## 10. Training data and cardio completion

- Verify that every bundled exercise has explicit primary muscle targets. Exercise the picker, set confirmation, editing, and workout save. Check incline press and lateral raises in both themes. Confirm that Progress uses only completed working sets within each selected local date range.
- Verify same-day check-in deduplication, consecutive local calendar days, missed-day expiry, midnight rollover, offline replay of the original date, and propagation to another signed-in device. Verify retries and confirm that a sync failure leaves local records and pending work intact.
- Before marking cardio complete, verify on physical Android and iOS devices. Compare sensor steps and timestamps with observed activity, compare GPS distance and pace with a measured route, and test pause, screen lock, background execution, permission revocation, process termination, offline saves and reconnection. Record platform, OS version, source, observed counts, and route differences. A changing counter, displayed map, or emulator result establishes only UI or simulated behavior.
- Document supported Health Connect, HealthKit, and wearable sources and test their real data before claiming support. Report unavailable hardware, unverified production sync, unsupported conditions, and any unfinished requirements explicitly.
