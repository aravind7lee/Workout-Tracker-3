# 3D onboarding athlete

`assets/athlete3d/` holds the page the onboarding shows in a WebView (an iframe on the web):

- `index.html` and `athlete3d.js`: the viewer, `viewer.js` bundled with three.js 0.170.0 by `build.sh`.
- `male.js`, `female.js`: Microsoft Rocketbox `Sports_Male_01` and `Sports_Female_02` (MIT), as base64 glTF with a hair mask for greying.
- `LICENSES.txt`: the Rocketbox and three.js licences.

To rebuild the characters, serve a folder holding the Rocketbox FBX and TGA files and three.js, open
`convert.html?n=Sports_Male_01&o=male` (and the female) in Chrome, then `mask.html?g=male`, and
wrap each `.glb` and mask as `(window.GRIND_ATHLETE=window.GRIND_ATHLETE||{}).male={glb:"…",hairMask:"data:image/png;base64,…"};`.

The Flutter side is `lib/widgets/athlete_3d.dart`; it sends height, build and grey level to `athlete.set()`.
