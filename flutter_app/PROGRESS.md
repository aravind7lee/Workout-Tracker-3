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

## Premium UX (8)

- [x] F1 Move sign-out and account deletion to the end of Settings, preserving confirmation and navigation.
- [x] F1 Put progress and body metrics before account links, with one-tap Settings and wrapping names.
- [x] F2 Audit every circular spinner; keep action indicators and match loading skeletons to their content.
- [x] F2 Preserve loading, timeout, error and empty states and document each spinner decision.
- [x] F3 Centralize selection, light, medium and heavy feedback; wire user actions and prevent duplicate/restore/sync feedback.
- [x] F4 Resolve Today in order: draft/live, scheduled, last session, empty.
- [x] F4 Show the resolved workout, start it prefilled without overwrites, morph in/out and refresh after save and rollover.
- [x] F5 Morph Home plan/workout and History cards into details and preserve list position.
- [x] F5 Make the live bar follow vertical drag with interruptible distance/velocity snapping and tap support.
- [x] F6 Add one size-scaled plate per completed working set, cap at eight per side, and show overflow.
- [x] F6 Animate additions with one medium pulse, update on uncheck/delete/undo, restore statically, and hide with keyboard.
- [x] F7 Show a no-guilt return prompt once per break at ten days, excluding new users and live sessions.
- [x] F7 Offer light/normal/dismiss without changing saved data. Light uses 80% rounded down in display units, one fewer set, minimum two, and preserves bodyweight loads.
- [x] F8 Add opt-in local gym Settings with save, update, removal and while-in-use permission only.
- [x] F8 Check foreground distance and accuracy, show once per local day before training, and start through Today.
- [x] F8 Handle location errors, document privacy and clear private data on account deletion.
- [x] Verify feature tests, full layout sweep, analyzer and inspected dual-theme screenshots.

### Premium UX decisions

- Today opens an editable session when there is no draft, routine or history. A scheduled or repeated session starts immediately. The active editor transfers its draft and clock when the session opens from another route.
- The live bar opens after an 84 dp pull or a shorter upward fling above 550 dp/s. Cancel returns the bar to its starting position. The barbell shows the first eight completed working sets and scales them against the heaviest completed working set, including any hidden by the count.
- The nutrition milestone uses the daily calorie target. Its once-per-day marker is account-scoped. A PR's forge stamp provides the workout finish pulse. With reduced motion, saving a workout with a PR supplies that pulse directly.
- Comeback uses local calendar dates and the latest saved strength session as the break ID. It preserves logged warm-ups in repeated plans, trims working sets only, and rounds a light session down in the current weight unit.
- Gym Arrival accepts fixes accurate to 50 m within 150 m of the gym. A completed strength or cardio session counts as training that day. The prompt runs on foreground open/resume only. Coordinates use Android’s no-backup directory and a backup-excluded iOS directory.

### Circular spinner audit

| File | Lines | Decision and reason |
| --- | --- | --- |
| `analytics_profile_screen.dart` | 1821 | Kept inside Update now. |
| `auth_screen.dart` | 265 | Kept inside the sign-in/create-account button. |
| `chats_community_screen.dart` | 438, 932, 1147, 2226 | Kept inside Send, Publish and Like controls. |
| `chats_community_screen.dart` | 1832 before | Replaced older-message pagination with a bubble skeleton while the request is active and a load control while idle. |
| `explore_extras_screens.dart` | 531, 2571, 2753 | Kept inside Clone, Refresh and Send support message. |
| `fitness_hub_screens.dart` | 369, 2040 | Kept inside Check in and Share. |
| `fitness_hub_screens.dart` | 882, 1387 before | Replaced Achievements and Progress report header indicators with content-shaped loading states. |
| `library_screen.dart` | 871, 1801 | Kept inside Submit review and Save set. |
| `my_profile_screen.dart` | 458, 723, 1352, 1457 | Kept inside Save measurement, Save profile, Crop and Refresh profile. |
| `nutrition_screen.dart` | 957, 1645, 2004, 2213 | Kept inside Log meal, Recalculate, Save meal and online lookup. |
| `nutrition_screen.dart` | 4604 before | Replaced barcode lookup with a nutrition form skeleton and retained the manual-entry fallback. |
| `onboarding_screen.dart` | 1313 | Kept inside Accept & Start. |
| `pr_celebration_screen.dart` | 316 | Kept inside Share. |
| `privacy_legal_screen.dart` | 142, 335 | Kept inside Delete/Erase and Submit report. |
| `profile_settings_screen.dart` | 653, 1100, 1450, 1537 | Kept inside Apply targets, Save profile, Save preferences and Update now. |
| `workout_session_screen.dart` | 2291, 5155 | Kept inside Finish & save and Share. |

### Premium UX verification

- Flutter analyzer reported `No issues found!`. Flutter test reported `01:40 +161: All tests passed!`. The layout sweep covered 320, 360, 390 and 1024 dp. The new flow tests covered 1.3× text, reduced motion, draft handoff, History scroll restoration and account isolation.
- Inspected 22 light/dark widget captures and two contact sheets in `/mnt/d/WTT/_shots/premium-ux/`. The Android gym storage handler compiled against Android API 36 and the Flutter embedding. The iOS AppDelegate passed a Swift syntax check.
- NOT VERIFIED ON DEVICE — GPS arrival and permission flows, haptic feel, VoiceOver/TalkBack and gesture smoothness. Xcode and on-device iOS integration were not run. No APK, AAB or IPA was built. No commit, push, deployment or release was made.

## Premium UX fixes

- [x] Fix 1 Keep signed-in account actions at the bottom of main Settings only; keep guest Sign in entry points and verify navigation.
- [x] Fix 2 Add change-only selection feedback to Activity History and audit selection controls across the app.
- [x] Fix 3 Measure Comeback from the latest saved strength or cardio activity; verify the threshold, once-per-break and live-session rules.
- [x] Fix 4 Put the Today card above the fold as the sole primary start action; reuse the start sheet through Other options.
- [x] Fix 5 Draw a 56 dp live barbell with distinct load sizes, sleeves and collars; verify eight pairs, overflow and existing session behavior.
- [x] Verify analyzer, tests and inspected light/dark renders at phone and tablet widths.

### Decisions

- Main Settings keeps the existing deletion dialog and hosts the optional web portal. Guest Sign in remains in Settings, Data, Progress and the drawer. Guest data erasure in Privacy & legal is still available.
- Comeback uses the latest saved strength or cardio completion date in local time. Strength break IDs stay compatible with existing dismissals. Cardio-only history with no routine opens workout setup from the welcome sheet.
- Today appears above the hero on phones and alongside it on tablets. Other options uses the existing start sheet and its routine, empty workout and saved-routine destinations.
- The live barbell uses a 56 dp drawing area. Its sleeves stay proportional as plates accumulate. The overflow label moves below the drawing only when available width and text scale require it.
- Date-picker feedback fires on a changed date or range after confirmation. The Material calendar preview is quiet, including when cancelled.

### Selection feedback audit

| Surface | Controls changed |
| --- | --- |
| Activity History | Day/Week, area chips and Show all activity, week-strip days, previous/next, Jump to today and confirmed date picker |
| Shell, authentication and privacy | Drawer tab destinations, shell and sign-in theme toggles, sign-in/register mode, sign-in and account-confirmation password visibility, report dialog’s Also block checkbox |
| Workouts and Community | Routines/Programs/Custom splits and Channels/Feed/Users tabs, split and exercise filters, plan exercise checkboxes, builder weekdays, program weeks/days and previous/next arrows, schedule assignments, favorite exercises and programs, community category chips |
| Workout session and Library | Bar-weight and exercise muscle chips, set type and RPE, rest-duration choices, equipment/mechanic/muscle filters, review stars, custom exercise type |
| Progress, History and streaks | Trained Areas periods and date range, muscle insight period/map selections, report segments, workout calendar days, history category and sharing chips, achievements filters, streak heatmap days |
| Cardio, steps, reminders and Gym Arrival | Recorder sport and map/metrics toggle, manual sport/intensity, step history range and cardio history filters, device step-tracking switch, reminder weekdays, Gym Arrival opt-in |
| Nutrition, search, athlete setup and export | Nutrition date picker/arrows/Today, food category, water reminders, search/browse scope and meal category, athlete gender/goal/activity/experience, units and split selection, training-frequency choices, Settings units/time/rest choices, JSON/CSV radios |

### Verification

- Flutter analyze reported `No issues found! (ran in 34.5s)`. The full suite reported `02:22 +180: All tests passed!`, including `premium_ux_test.dart` and the layout overflow sweep.
- Rendered and inspected Light and Dark at 360, 390 and 1024 dp with 1.3× text. Screenshots and contact sheets are in `/mnt/d/WTT/_shots/premium-ux-fix/`.
- NOT VERIFIED ON DEVICE — Android/iOS vibration feel, VoiceOver/TalkBack date-picker announcements and barbell animation frame pacing. No APK, AAB or IPA was built. No commit, push, deployment or release was made.

## Visual features

- [x] Turnable Muscle Body. The single rotating figure, period and history details, muscle chips and weekly liquid fill use the existing anatomy paths.
- [x] Paint Your Workout. The canvas and chips select the same muscles. Suggestions cover the most selected muscles within eight unique exercises. Undo restores the previous selection and edits. Draft recovery protects unfinished sessions.
- [x] Workout Preview. Scheduled and repeated workouts play the exercise sequence and use Today’s existing start action.
- [x] Route Replay. Recorded segments play over 10 seconds with an 80 m pace window and bands outside ±10% of the session average. Replay excludes pause gaps, and older recordings without timing use a single line color.
- [x] Analyze, test and inspect light and dark captures at 320 and 390 dp.

Painted workouts retain the lower rep bound from the catalog and the session’s add-exercise weight defaults. Changing the selected muscles refreshes the suggestions. The layout tests load the app’s fonts independently of screenshot capture.

Flutter reported `No issues found! (ran in 5.3s)` and `01:41 +211: All tests passed!`. The suite includes 31 visual-feature tests and the existing overflow sweep. Captures are in `/mnt/d/WTT/_shots/visual-features/`. Touch feel, haptics, sensors, frame pacing and screen readers were not verified on a physical device.
