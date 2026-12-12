# GrindX UI system

- **Surfaces:** `--bg`, `--bg-soft`, `--bg-accent`; dark is near-black and light is cool white.
- **Type:** high-contrast display headings, readable neutral body text, uppercase utility labels only for short navigation/status labels.
- **Spacing:** 8px base rhythm; page gutters 16px mobile / 24px tablet / 48px desktop.
- **Shape:** 12px cards, 16px panels, full-round controls only for compact icon actions.
- **Feedback:** red is the primary action/accent; green, amber, and red communicate success, caution, and error without being the sole indicator.
- **Interaction:** 44px minimum touch target, visible keyboard focus, subtle 180–300ms motion, and reduced-motion support.
- **Theme rule:** preserve deliberate media/dark surfaces; theme only surrounding UI and maintain readable foreground contrast.

## Flutter mobile screens

- Use the supplied Rook light and dark screens as the layout reference. Apply the same hierarchy to the matching GrindX routes.
- Use Inter, warm white and stone surfaces in light mode, and black and warm charcoal in dark mode. Reserve vermilion for selections, progress and important state changes. Use a black primary action in light mode and a white one in dark mode.
- Lead the home screen with a training photo, a workout action, a training-week summary and quick-start routines. Keep Home, Workouts, Progress and Profile in the navigation bar. Keep Nutrition, Community, Cardio and settings reachable from More or their contextual actions.
- Use compact exercise and routine rows, sheet-based filters and confirmations, and tabular figures for time and lifting data. Keep the workout clock behind an explicit Start action.
- Use the same artwork and scrim behavior in both themes. Match reference assets when available and record any substitutions in the delivery notes.
