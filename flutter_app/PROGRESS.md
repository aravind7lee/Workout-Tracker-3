# Flutter goal

- [x] 1 Load map / Muscle focus
- [x] 2 Volume split by muscle
- [x] 3 Body-weight ruler logger
- [x] 4 Program week-by-week view
- [x] 5 Week calendar for plans
- [x] 6 Coach Readiness
- [x] 7 Coach suggestions
- [x] 8 Session paused screen
- [x] 9 Workout rating
- [x] 10 Workout Notes
- [x] 11 Reorder exercises
- [x] 12 Warm-up generator
- [x] 13 Swap-exercise sheet
- [x] 14 Notifications screen
- [x] 15 Preferences screen
- [x] 16 Reminders screen
- [x] 17 Export data
- [x] 18 Empty / Offline / Skeleton states

## Defaults

- Volume uses completed positive-weight sets and 7, 30 or 90 local calendar days.
- The weight ruler starts at the latest recorded weight and keeps the existing 20–350 kg range.
- Catalog programs space their published training frequency across a Monday-start week and repeat their published sessions. Custom calendars use saved weekdays.
- Readiness is a training-load estimate using the last two seven-day windows.

## Additional reference audit

- [x] 19 Reviewed all 23 references and mapped the existing launch, onboarding, sign-in, workout setup/logging, rest, PR celebration, form check, routine editor, exercise detail, profile, and history routes.
- [x] 20 Add dedicated session rest preferences.
- [x] 21 Recover the main workout tab's local session after an app restart.
- [x] 22 Add a custom exercise form that saves to the on-device library.
- [x] 23 Add a strength trend view for consecutive training weeks.
- [ ] 24 Add email-code verification and Apple/Google sign-in. Requires an auth contract and provider configuration outside this Flutter-only work.
- [ ] 25 Add Pro checkout, purchase restoration, and subscription management. Requires configured store products and entitlement handling.
- [x] 26 Offer optional workout reminder setup at the end of first-run onboarding. Schedule and permission requests occur only when the user saves.

## Additional defaults

- The coach uses workout counts, rest days, and change in positive-weight volume over two full seven-day windows. Readiness is an estimate from logs.
- Saved routines can repeat on several selected weekdays. Workout reminders default to Monday, Wednesday, and Friday at 18:00 and begin only after the user enables and saves them.
- Workout ratings, custom exercises, and the recoverable strength draft are device-local. Workout notes use the app's existing workout synchronization and backup path.
- The export writes JSON or CSV to the clipboard through the existing backup flow.
- The strength trend compares the last three complete Monday-start weeks and uses estimated 1RM from completed working sets of up to 12 reps.

## Glass controls, Nutrition, and cardio follow-up

- [x] Add Nutrition to the bottom navigation and tablet rail. Keep the meal action reachable on narrow phones.
- [x] Apply the shared glass action style to workout, cardio, and training insights. Add a reduced-motion-aware splash transition.
- [x] Show front and back muscle contours, six focus groups, and volume compared with the previous period. Offer progression for the next barbell set after two matching workouts.
- [x] Add quick sport selection, GPS preview, a prior-route overlay, an expanded metrics view, and editable activity details before saving.
- [x] Verify the required image, font, and Android icon assets. The local web favicon matches the supplied archive and the Flutter server serves it.
- [x] Flutter analysis clean, 81 tests passed, and 16 light/dark renders captured. Commit `92bcf18` pushed to GitHub main. No APK built.
- [ ] On Android and iOS hardware, verify permissions, GPS acquisition and route recording, paused movement exclusion, app backgrounding, and recovery of a paused activity.
- [ ] Strava's popularity heatmap and 3D terrain are outside the current map implementation. The app overlays previously recorded GrindX routes using OpenStreetMap tiles.

- [x] JSON and CSV backups include all stored cardio sessions and daily steps, including older records, GPS segment breaks, and the current step goal. Flutter analysis and 81 tests passed. Reviewed light, dark, and offline export renders. Pushed as `ad169ad`.
- [x] GPS recording splits the route after an inaccurate fix and rejects stale fixes and impossible jumps. A simulated Android location stream verifies permission denial, a weak-signal gap, and pause/resume without charging distance across the gap. Flutter analysis and 82 tests passed. Pushed as `fdf7888`.
- [x] Recovery skips drafts already saved to cardio history and serializes draft writes so a pending snapshot cannot undo a reset. Verified saved and unfinished recordings using a temporary SQLite startup test. Flutter analysis and all 82 tests passed. Pushed as `04dedf9`.

## Liquid Glass and workout interaction pass

- [x] R14 Shared glass surfaces, accessibility fallback, and visual sweep.
- [x] R1 Schedule one OS rest alert for each active deadline.
- [x] R2 Bind screen wake lock to visible running sessions.
- [x] R3 Restore removed sets and exercises at their original position.
- [x] R4 Render exercise-specific muscle-map thumbnails.
- [x] R6 Animate set confirmation and rest entry with reduced-motion support.
- [x] R7 Add container transforms and a shared route transition.
- [x] R8 Add duplicate and undoable delete gestures for sets and meals.
- [x] R9 Match loading skeletons to screen structure.
- [x] R10 Route transient feedback through one branded message.
- [x] R11 Slide the glass navigation indicator and fade retained tabs.
- [x] R12 Animate summary values and charts on first display.
- [x] R13 Share rendered workout and PR cards through the OS sheet.

### Verification

- Flutter analysis passed. All 115 Flutter tests passed, including the light and dark layout sweep.
- Reviewed light and dark captures of the dock, Home, and glass sheet. Widget tests covered exact-alarm fallback, set removal and undo, accessibility fallbacks, and the share plugin’s PNG payload. A temporary SQLite integration test exercised meal duplication, deletion, undo, and queue cleanup.
- [ ] On physical Android and iOS phones, verify locked/background rest alerts, wake lock, haptics, OS sharing, gestures, and frame timing. Android denied-alarm fallback may arrive late in the background. Notification sound and vibration follow the device’s notification settings.
- [ ] Verify meal deletion and duplication against a signed-in cloud account after reconnecting.

## Live workout and training tools

- [x] F1 Match the Training focus card to the Home summary glass.
- [x] F2 Draw labeled equipment symbols for exercise thumbnails.
- [x] F3 Tune shared glass edges, reflections, and depth.
- [x] N1 Keep the recoverable workout in shared state and add a return bar.
- [ ] N2 Publish the current set and rest deadline on native lock screens. Native code implemented. Device verification pending.
- [ ] N3 Schedule voice or tone rest cues from the shared deadline. Scheduling tests passed. Locked iOS music ducking is unavailable through local notifications.
- [x] N4 Compare working sets with the last matching workout.
- [x] N5 Store and unlock private voice notes at completed-set targets.
- [x] N6 Present saved PRs as an engraved plate rack.
- [x] N7 Fill muscle regions from weekly working sets and respond to tilt.
- [x] N8 Scan food barcodes and preview editable nutrition before saving.
- [ ] N9 Expose today's workout through native widgets and shortcuts. Flutter routing tests passed. Native installation and launcher behavior need device checks.
- [x] N10 Show contextual first-use tips with a Preferences replay action.

### Verification and platform limits

- Flutter analysis found no issues. All 129 Flutter tests passed, including the full responsive sweep, the SQLite migration and the native launch handoff.

- Reviewed 390 px light and dark captures of Home, Library, glass sheets, the workout bar, Ghost Lifter, Progress, Time Capsule, Iron Forge, and Nutrition. Captures are under `/mnt/d/WTT/_shots/live-workout/final`.
- Android uses an ongoing notification and requests transient audio focus for the exact spoken cues. With exact alarms denied, Voice falls back to the spoken completion notification and omits the advance cue to avoid a late warning.
- iOS uses ActivityKit on 16.2+ and system-delivered spoken notification sounds. System notification audio controls locked-screen playback. App-controlled music ducking while iOS is suspended remains unavailable through that path.
- The widget uses the first saved routine scheduled for the local weekday in Plan Calendar. Without a scheduled routine, the shortcut opens workout setup.
- [ ] Build and sign the iOS app and WidgetKit extension in Xcode with the `group.www.arav.grindx` App Group.
- [ ] Verify lock screen, media ducking, camera, microphone, tilt, widget/shortcut, and glass frame timing on physical phones.

## Workout finish and glass refinement

- [x] N4 Replay the matched working set at a steady tempo and shatter once on a win.
- [x] N5 Present newly unlocked vaults in sequence after a saved workout.
- [x] N6 Automatically forge the heaviest new record before the vaults.
- [x] F3 Strengthen dark glass translucency and verify contrast and solid fallbacks.

- Flutter analysis was clean and all 138 tests passed, including the layout sweep. Reviewed light and dark widget-test captures at 390 px in `/mnt/d/WTT/_shots/fix-n4-n6-f3/`. The light Home capture matches its baseline.
- On-device checks remaining: haptics, voice-note playback, TalkBack and VoiceOver, and glass scroll performance. No APK was built, Gradle was not run, and no app was installed.
