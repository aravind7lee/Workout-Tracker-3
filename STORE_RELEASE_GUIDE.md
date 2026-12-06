# GRIND-X App Store & Google Play Release Guide (`www.arav.grindx`)

This document tracks every production release configuration implemented in this repository and the remaining owner-supplied credentials, macOS/Xcode build steps, and Store Console submissions required before publishing **GRIND-X**.

> [!IMPORTANT]
> **Application Identifier Change Notice**
> The Flutter app package/bundle identifier has been updated to **`www.arav.grindx`** on both Android (`applicationId` / `namespace`) and iOS (`PRODUCT_BUNDLE_IDENTIFIER`).
> - If an earlier build was installed under `com.grindx.grindx_app` (Android) or `com.grindx.grindxApp` (iOS), **`www.arav.grindx` is treated as a brand-new application ID** by Android, Google Play, Apple Developer, App Store Connect, and Firebase.
> - Prior `com.grindx.*` installations cannot upgrade in place to `www.arav.grindx`.
> - Re-register **`www.arav.grindx`** inside Firebase Console for both Android (`google-services.json`) and iOS (`GoogleService-Info.plist`).

---

## 1. Repository Configurations Implemented

### Android (`flutter_app/android/`)
- **Identifiers & Entry Point**:
  - `namespace = "www.arav.grindx"` and `applicationId = "www.arav.grindx"` in `flutter_app/android/app/build.gradle.kts`.
  - Moved `MainActivity.kt` to `flutter_app/android/app/src/main/kotlin/www/arav/grindx/MainActivity.kt`.
- **2026 Google Play SDK & Security Policies**:
  - `compileSdk = maxOf(flutter.compileSdkVersion, 36)` and `targetSdk = maxOf(flutter.targetSdkVersion, 36)` (Android 16; mandatory for Google Play submissions from August 31, 2026 onward).
  - R8 shrinking & resource optimization enabled on `release` builds (`isMinifyEnabled = true`, `isShrinkResources = true`, `flutter_app/android/app/proguard-rules.pro`).
  - `android:allowBackup="false"` set in `AndroidManifest.xml` to protect local SQLite/token state.
  - `com.google.android.gms.permission.AD_ID` stripped with `tools:node="remove"` because GRIND-X has no advertising SDKs.
  - Resizable activity without screen-orientation lock preserved for tablet/foldable compatibility.
  - Custom URL scheme deep link (`grindx://app`) wired in `AndroidManifest.xml`.
- **Release Signing & Icons/Splash**:
  - Conditional release signing via `flutter_app/android/key.properties` or environment variables (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`); `REQUIRE_RELEASE_SIGNING=true` enforces signing when required.
  - Sample template at `flutter_app/android/key.properties.example` (`key.properties`, `*.jks`, and `*.keystore` are git-ignored).
  - Branded legacy icons (`mipmap-*`), Android adaptive icons (`mipmap-anydpi-v26`), and dark `#0F1115` splash assets (`launch_background.xml`, `values/styles.xml`) generated from `flutter_app/assets/images/logo.png`.

### iOS (`flutter_app/ios/`)
- **Identifiers & Info.plist**:
  - `PRODUCT_BUNDLE_IDENTIFIER = www.arav.grindx` (`www.arav.grindx.RunnerTests` for tests) in `Runner.xcodeproj/project.pbxproj`.
  - `CFBundleDisplayName` and `CFBundleName` set to `GRIND-X`.
  - `ITSAppUsesNonExemptEncryption` set to `<false/>`.
  - Custom URL scheme `grindx` registered in `CFBundleURLTypes`.
  - Purpose strings present for Motion (`NSMotionUsageDescription`), Foreground Location (`NSLocationWhenInUseUsageDescription`), Photo Library (`NSPhotoLibraryUsageDescription`), and Camera (`NSCameraUsageDescription`).
- **Apple Privacy Manifest (`ios/Runner/PrivacyInfo.xcprivacy`)**:
  - Registered in Xcode `Runner` target Resources (`project.pbxproj`).
  - Declares `NSPrivacyTracking = false`, collected app-functionality data types, and Required Reason APIs (`CA92.1` UserDefaults, `C617.1` FileTimestamp, `E174.1` DiskSpace, `35F9.1` SystemBootTime).
- **Icons & Launch Screen**:
  - Full `AppIcon.appiconset` generated from `logo.png` in opaque `#0F1115` 24-bit RGB PNG format (zero alpha channel, including `1024x1024`).
  - `LaunchScreen.storyboard` and `LaunchImage.imageset` updated to `#0F1115` dark backdrop with GRIND-X wordmark.

### Mandatory In-App Store Compliance Features (`backend/` & `flutter_app/`)
- **Account & Data Deletion (Apple Guideline 5.1.1(v) & Google Play User Data Policy)**:
  - Backend `DELETE /api/users/account` (`backend/services/accountDeletionService.js`) verifies the authenticated user's password via `bcryptjs` and deletes all owned records across `Workout`, `Plan`, `Achievement`, `BodyMetric`, `DailyStepLog`, `CardioSession`, `ChatMessage`, `Post` (plus likes/comments pull), `Meal`, `NutritionGoal`, `Review`, `DeviceToken`, `NotificationDispatch`, `ModerationReport`, and `User`.
  - Flutter exposes **"Delete Account & All Cloud Data"** (Cloud password check) and **"Erase Guest Profile & Local Data"** (Guest local SQLite wipe) in both **My Profile** and **App Settings**, plus **Privacy, Safety & Legal**.
- **User-Generated Content Moderation (Apple Guideline 1.2 & Play UGC Policy)**:
  - Report abuse/harassment/spam (`POST /api/users/moderation/report`) and Block User (`GET/POST/DELETE /api/users/moderation/blocked`) added on backend & Flutter.
  - Community Posts, Comments, and Chat Messages expose **Report** and **Block Athlete** actions; blocked authors' posts, comments, and chat messages are immediately hidden locally and excluded by backend `GET /api/posts` and `GET /api/chat/messages`.
  - Baseline severe-abuse filter enforced on both Flutter client and backend (`moderationService.js` / `moderation_filter.dart`).
- **Privacy Summary & Health Disclaimer (`flutter_app/lib/screens/privacy_legal_screen.dart`)**:
  - Accessible on the Sign In screen, My Profile, App Settings, and Community Guidelines banner.
  - Supports `--dart-define=PRIVACY_POLICY_URL=...`, `ACCOUNT_DELETION_URL=...`, and `SUPPORT_EMAIL=...` once hosted URLs are published.

---

## 2. Owner-Supplied Setup & Build Commands

### A. Android Upload Keystore & Play App Bundle (`.aab`)
1. Generate a private upload keystore (keep backed up safely offline — never commit `.jks` or passwords):
   ```bash
   keytool -genkey -v -keystore grindx-upload-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias grindx-upload
   ```
2. Copy `flutter_app/android/key.properties.example` to `flutter_app/android/key.properties` and fill your keystore path and passwords, **or** configure CI repository secrets in `.github/workflows/build-flutter-apk.yml`:
   - `ANDROID_KEYSTORE_BASE64`
   - `ANDROID_KEYSTORE_PASSWORD`
   - `ANDROID_KEY_ALIAS`
   - `ANDROID_KEY_PASSWORD`
   - `GOOGLE_SERVICES_JSON_BASE64`
   - Optional Actions Variables: `PRIVACY_POLICY_URL`, `ACCOUNT_DELETION_URL`, `SUPPORT_EMAIL`
3. Build a signed Google Play App Bundle:
   ```bash
   cd flutter_app
   REQUIRE_RELEASE_SIGNING=true flutter build appbundle --release \
     --dart-define=PRIVACY_POLICY_URL=https://your-domain.example/privacy \
     --dart-define=ACCOUNT_DELETION_URL=https://your-domain.example/delete-account \
     --dart-define=SUPPORT_EMAIL=support@your-domain.example
   ```
   Output: `flutter_app/build/app/outputs/bundle/release/app-release.aab`.

### B. iOS Release Archive & App Store Connect (macOS Required)
> [!WARNING]
> **Apple Xcode 26 / iOS 26 SDK Requirement (Effective April 28, 2026)**
> Apple App Store Connect requires iOS apps uploaded on or after April 28, 2026 to be built with **Xcode 26 (iOS 26 SDK)** on macOS.
1. Place `GoogleService-Info.plist` for `www.arav.grindx` at `flutter_app/ios/Runner/GoogleService-Info.plist` and add it to the Xcode `Runner` target.
2. In Xcode (`open flutter_app/ios/Runner.xcworkspace`), verify:
   - **Signing & Capabilities** -> select your Apple Developer **Team** for `Runner` (`www.arav.grindx`).
   - Enable **Push Notifications** and verify `Runner.entitlements` uses `aps-environment = production` for Archive/TestFlight/App Store.
3. Copy `flutter_app/ios/ExportOptions.plist.example` to `flutter_app/ios/ExportOptions.plist` and set `teamID`.
4. Build and export the archive on macOS:
   ```bash
   cd flutter_app
   flutter pub get
   flutter build ipa --release --export-options-plist=ios/ExportOptions.plist \
     --dart-define=PRIVACY_POLICY_URL=https://your-domain.example/privacy \
     --dart-define=ACCOUNT_DELETION_URL=https://your-domain.example/delete-account \
     --dart-define=SUPPORT_EMAIL=support@your-domain.example
   ```

---

## 3. Store Console Pre-Submission Checklist (Owner Required)

- [ ] **Hosted Privacy Policy URL**: Required in both Google Play Console (*App content -> Privacy policy*) and App Store Connect (*App Information*).
- [ ] **Hosted Web Account Deletion URL**: Google Play requires a public web link where users can request account/data deletion outside the app (in addition to our in-app flow).
- [ ] **Support Contact & App Review Test Account**: Provide a real monitored support email/URL and create a dedicated non-personal demo login account in App Store Connect / Play Console review notes (since social community & cloud sync features require sign-in).
- [ ] **Google Play Data Safety Form**: Declare Name, Email, Photos (optional avatar), Fitness Info (workouts/steps/nutrition/metrics), Precise Location (optional active cardio GPS only, never background), App Interactions/User Content, and Device ID (FCM push token); confirm **Encrypted in transit**, **Data can be deleted by user**, and **Not shared with third-party advertisers**.
- [ ] **Google Play Health Apps Declaration**: Complete the Health & Fitness declaration honestly (Activity & Fitness / Nutrition; no medical device claims).
- [ ] **App Store Connect Privacy Labels**: Match `PrivacyInfo.xcprivacy` (Data Linked to You, Used for App Functionality, Tracking = No).
- [ ] **Screenshots & Metadata**: Provide 6.5"/6.7" & 13" iPad screenshots (since `TARGETED_DEVICE_FAMILY = "1,2"`) and Play phone/7"/10" screenshots.
- [ ] **Backend Production Deployment**: Deploy updated `backend/` (`DELETE /api/users/account`, `/api/users/moderation/*`, `ModerationReport`, `User.blockedUsers`) to Render before store review testing.
