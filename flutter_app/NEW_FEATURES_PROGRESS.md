# New features

## Data and shared requirements

- [x] Offline real user data and no server changes
- [x] Safe local database migration, account isolation, deletion and export
- [x] Distance and weight unit support
- [x] GrindColors and GrindText in both themes
- [x] Safe-area layouts at 320, 390, 600 and 840 in both orientations at 100% and 200%
- [x] 48 dp touch targets, screen reader labels, non-colour cues and tap alternatives
- [x] Reduced motion, lifecycle cleanup and GrindHaptics
- [x] Loading, empty, error and permission states where applicable
- [x] Preserve existing behaviour

## Cardio

- [x] Ghost Race dot follows the timed guide by moving time
- [x] Show live time and distance gaps at matched distance
- [x] Freeze on pause and suppress gaps more than 40 m off route
- [x] Show finish result and unavailable state for untimed guides
- [x] Explored Map shows all saved paths on a dimmed map
- [x] Show unique and latest new distance with approximately 25 m tolerance
- [x] Preserve segment gaps and scale to hundreds of routes
- [x] Elevation Ribbon uses real altitude with drag and rotation buttons
- [x] Smooth altitude and show climb and extrema
- [x] Explain missing altitude
- [x] Route Poster uses tile-free line art with metadata, share and save
- [x] Trim around 200 m from each end by default

## Steps

- [x] Plot today's timestamped steps by hour with tappable segments and current-hour marker
- [x] Explain missing timestamps and permissions
- [x] Offer four named trails with approximate distances
- [x] Advance by real step distance and celebrate milestones once
- [x] One active trail with switch confirmation, retained completions and no duplicate days
- [x] Goal Rescue after 17:00 uses recent cadence or 110 steps/minute
- [x] Start Walking in one tap and hide once goal is met

## Nutrition

- [x] Fuel Core visualizes macros against targets with exact numbers
- [x] Show over-target values neutrally and update with logs and dates
- [x] Plate Builder supports drag and tap from catalog, recent, recipes and barcode
- [x] Edit portions, remove items and update macros
- [x] Log a meal or save a template
- [x] Recipe Lab supports CRUD, grams and all ingredient sources
- [x] Per-serving macros, fractional logging and invalid input feedback
- [x] Suggest 3–5 familiar items matching calorie and protein needs, with reasons
- [x] Catalog fallback, met-target state and logging with Undo
- [x] Usuals use three or more logs in the same time window over 30 days
- [x] Usuals one-tap logging with Undo and no duplicate taps

## Energy

- [x] Clamp estimated intake minus lifting, cardio and steps to 0–100% of target
- [x] Animate changes and avoid counting session steps twice
- [x] Explain estimate and missing inputs in the breakdown

## App-wide

- [x] Replace all RefreshIndicators with plates, preserving refresh behaviour and outcomes
- [x] Quick Fan for Home tab and tablet rail with five working actions
- [x] Preserve normal tap, dismiss by outside tap and back, accessible actions and one-time hint
- [x] QR plan share and scan using existing scanner
- [x] Versioned plan-only payload with 20 exercises, no weights or personal data
- [x] Strict payload validation, preview, non-destructive import and clear errors
- [x] Edit Home supports drag, move buttons, hide/show, animation and reset
- [x] Today cannot be hidden, layout is per-account, and new cards appear automatically

## Verification

- [x] Required unit and migration tests
- [x] Widget tests for each feature including empty, reduced motion and 320 at 200%
- [x] Full Flutter analysis and tests clean
- [x] Inspected 320 and 390 screenshots of every feature in both themes
- [x] Final acceptance audit and report

## Implementation decisions

- Goal Rescue uses measured walking or hiking sessions from the previous seven days first, then recorded daily active-minute cadence. The fallback is 110 steps per minute.
- Virtual trails show schematic progress. The explored map counts sampled path distance within a 25 m tolerance and uses the app's existing optional basemap tiles.
- Route posters use 1080 × 1080 PNG files. Save writes to the app's Documents folder. Share opens the platform share sheet.
- Food suggestions display the qualifying options available when fewer than three fit the remaining calories. A usual is determined from its local time-of-day window.
- Energy uses saved activity calorie values plus a body-weight-scaled estimate for steps outside recorded cardio. Athlete setup or saved nutrition targets supply the calorie goal.

The screenshot set contains four 200% captures per feature. Supplemental validation checked a saved PNG’s 1080 × 1080 dimensions and processed 450 routes containing 45,000 samples. That check measured calculation time, separately from rendering on a phone.

## Verification results

- Flutter analysis produced `No issues found! (ran in 29.9s)`.
- The full Flutter test suite produced `03:09 +273: All tests passed!`.
- The supplemental PNG and route-scale checks produced `00:05 +2: All tests passed!`.
- The tested Flutter source, tests and dependency manifests match the project files.
- Physical-device GPS, step sensors, camera scans, sharing, haptics, frame smoothness and screen readers remain unverified on device.
