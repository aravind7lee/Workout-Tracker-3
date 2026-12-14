# Next-feature fixes
## Fuel Core
- [x] Upright glass capsule at least 180 dp with glow and highlight.
- [x] Three stacked equal-target sections filled bottom-up by consumption.
- [x] Distinct theme-consistent colors and exact labelled values beside sections.
- [x] Moving waves, smooth changes, and offscreen/background suspension.
- [x] Empty hint, full sections with overflow marks and exact excesses.
## Quick Fan
- [x] Home hold opens a staggered arc of five round actions above a dim backdrop.
- [x] Tablet rail opens sideways from Home.
- [x] Drag-release and release-then-tap both activate actions.
- [x] Outside tap, back and Home close into the anchor without clipping.
- [x] Preserve actions, hint, account checks, semantics and shortcuts alternative.
## Plate Builder
- [x] Drawn plate is a drop target and shows labelled calorie-proportional pieces.
- [x] Drag lift, target highlight and drop settlement.
- [x] Visible edit, steppers, exact entry, removal and live macros.
- [x] Tap add works and long names or more than eight foods stay readable.
- [x] Recipe Lab remains functional.
## Elevation Ribbon
- [x] Bounds fit at all rotation angles, using at least 80% of width or height.
- [x] Drawing is at least 220 dp tall and elevation changes are legible.
- [x] Ground shadow, shading, top edge, endpoints and labelled high point.
- [x] Flat and straight routes, pause gaps and missing altitude are handled.
## Verification
- [x] Both themes, four widths, both orientations, both text scales, 48 dp targets and semantics.
- [x] Reduced motion presents equivalent information and actions.
- [x] New behavior tests and existing suites pass.
- [x] Flutter analyzer passes.
- [x] 32 screenshots at 320 and 390 dp, light and dark at 100% and 200%, are saved in `/mnt/d/WTT/_shots/next-features/fix/` and inspected.
- [x] Final audit preserves data and scope, with no packages or release actions.

## Results
- Final widget and logic tests: `01:12 +85: All tests passed!`
- Full regression before the last label refinements: `06:03 +314: All tests passed!`
- Final analyzer: `No issues found! (ran in 29.8s)`
- Fuel is ordered protein, carbs, fat from bottom to top. Portions step by 5 g or 0.25 servings.
- Physical-device feel, haptics, frame smoothness and TalkBack/VoiceOver were not verified.
