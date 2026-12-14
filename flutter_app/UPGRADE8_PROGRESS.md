# GRIND-X Upgrade 8

## Exercise actions
- [x] Full + Plan, Form and Log Set labels.
- [x] Responsive wrapping at narrow widths and large text.
- [x] Preserve all three actions.

## Profile
- [x] Account actions in a separate bottom group.
- [x] Destructive delete, existing confirmation and guest and signed-in flows.
- [x] Refresh and privacy retain their position.

## Charts
- [x] Volume, strength and body-weight series support nearest-point drag, marker and exact readout.
- [x] Light feedback per changed point and vertical scroll preserved.
- [x] Tap and edge-safe readout.
- [x] Accessible navigation and one-point and empty states.

## Set dial
- [x] Drag, inertia and snapping within existing bounds.
- [x] Selection feedback per step.
- [x] Steppers and exact entry.
- [x] Plate view follows weight.
- [x] Cancel and existing save path.

## One-hand mode
- [x] Labelled persisted toggle.
- [x] Exercise, set, target and previous performance.
- [x] Thumb-reachable steppers and Done.
- [x] Shared set completion and rest, records, supersets, undo, saves and sync.
- [x] Navigate sets and exercises, skip, exit and normal finish.
- [x] Input survives orientation, lifecycle and view changes.

## Shared motion
- [x] Shared durations, curves and press scale.
- [x] Apply to Home, Workouts/Plans, exercise library, History, Progress and sheets.
- [x] Single haptic per user action.
- [x] Interruptible transitions and retained scroll position.
- [x] Reduced motion.
- [x] List updated surfaces.

## Sound pack
- [x] Original completion, PR and streak sounds.
- [x] Bundled assets played with audioplayers.
- [x] Account-scoped default-off settings and previews.
- [x] Music mixing, silent mode and rest cue coordination.
- [x] Exactly one sound, with PR priority.

## On This Day
- [x] Real historical and recent best sets in requested periods.
- [x] One daily comparison, strongest gain preferred, neutral copy otherwise.
- [x] Hide with insufficient data.
- [x] Details navigation, daily dismissal and Home editing.

## Verification
- [x] Flutter analysis and the complete regression suite, including the layout overflow sweep.
- [x] Focused tests for units, dial, one-hand completion, comparison, sounds and scaled actions.
- [x] Captured and inspected 64 screenshots at 320 and 390 dp in light and dark at 100% and 200% text.
- [x] Reviewed each acceptance point against the delivered code, tests and captures.

## Motion surfaces

- Home: Today, quick-start routines, recent workouts, setup, Cardio & Steps, body-fat guide, and On This Day.
- Workouts / Plans: routine preview, program calendar, and custom split calendar.
- Exercise library: exercise tiles to detail.
- History: workout entries to detail, preserving the original scroll position.
- Progress: Cardio & Steps, Iron Forge, PR Time Capsule, and the Training tools destinations.
- Shared glass sheets include consistent open/close timing and honour the theme's solid fallback.

## Implementation choices

- Settings keeps its existing account shortcuts. Profile also places its account controls after the last content group.
- Charts keep the selected date and value above the plot so the readout stays within the card at both ends.
- Set rulers use the existing 2.5 kg, 5 lb and one-rep increments. One-hand controls use the same mutable set and draft as the full editor.
- On This Day ranks weighted working sets by estimated strength, breaks ties by exercise name and uses local calendar dates.
- Sound previews work with Sounds off, subject to the same silent-mode and rest-cue guards as live cues.

## Verification output

- Focused tests and Settings compliance: `01:22 +23: All tests passed!`
- Analysis: `No issues found! (ran in 7.8s)`
- Full regression: `02:31 +334: All tests passed!`
- Device-only checks cover dial feel, haptics, audio mixing and ringer behaviour, animation smoothness, TalkBack and VoiceOver.
