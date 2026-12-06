# Firebase Cloud Messaging (FCM) Setup & Render Deployment Guide

GRIND-X uses **user-scoped Firebase Cloud Messaging (FCM)** across Android, iOS, and the Node.js/Express backend (`backend/`).

> [!IMPORTANT]
> **Client Config vs. Server Admin Credentials**
> - **Client config (`google-services.json` / `GoogleService-Info.plist`)**: Public app identifiers bundled into the Android/iOS binary so the device can talk to FCM/APNs and obtain a registration token. Never contains Admin privileges, and is **git-ignored** in this repo by default so each environment injects its own project config safely.
> - **Server Admin credentials (Service Account JSON / private key)**: High-privilege Google Cloud credentials stored **only on the backend** as Render secret environment variables. Never bundle the service account JSON into Flutter assets, mobile builds, or Git commits.

---

## 1. Local & Unconfigured Behavior
- Both the backend and Flutter app run cleanly without Firebase credentials:
  - Backend: `firebaseAdmin.js` detects missing credentials, marks FCM as `unconfigured`, never crashes Express/MongoDB, and returns HTTP `503` on `/api/notifications/test` rather than faking delivery.
  - Flutter app: `FcmService` catches unconfigured native Firebase initialization gracefully, marks `FcmStatus.notConfigured` in **Settings -> Push Notifications**, and keeps all offline workouts, SQLite storage, Socket.IO chats, and cardio/step tracking fully functional.

---

## 2. Firebase Console Project Setup
1. Open the [Firebase Console](https://console.firebase.google.com/) and create or select a Firebase project.
2. Ensure **Firebase Cloud Messaging API (V1)** is enabled (enabled by default on new Firebase projects; check under **Project Settings -> Cloud Messaging**).

---

## 3. Android Setup (`google-services.json`)
- **Android Application ID:** `www.arav.grindx` (configured in `flutter_app/android/app/build.gradle.kts`).
1. In Firebase Console, click **Add app -> Android**.
2. Enter Android package name: `www.arav.grindx`.
   *(If you previously registered `com.grindx.grindx_app`, add `www.arav.grindx` as a new Android app in Firebase Console and re-download `google-services.json`.)*
3. Download **`google-services.json`**.
4. Place it locally at:
   `flutter_app/android/app/google-services.json`
   *(Git-ignored via `flutter_app/.gitignore`.)*
5. When building with `flutter_app/android/app/build.gradle.kts`, Gradle automatically detects `google-services.json` and applies `com.google.gms.google-services`.
   - Notification channel configured natively: `grindx_training_updates` (`Importance.high`, monochrome icon `@drawable/ic_stat_grindx`).
   - Required permissions declared in `AndroidManifest.xml`: `POST_NOTIFICATIONS`, `INTERNET`, `ACCESS_NETWORK_STATE`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`, `WAKE_LOCK`.

### Optional: Injecting `google-services.json` in GitHub Actions APK Builds
To build release APKs via `.github/workflows/build-flutter-apk.yml` without committing `google-services.json`:
1. Base64-encode your `google-services.json` locally:
   - PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("flutter_app\android\app\google-services.json")) | Set-Clipboard`
   - macOS/Linux: `base64 -w 0 flutter_app/android/app/google-services.json`
2. In your GitHub repo -> **Settings -> Secrets and variables -> Actions**, create a secret named **`GOOGLE_SERVICES_JSON_BASE64`**.
3. Push to `main` (or trigger **Build GRIND-X Flutter APK** manually).

---

## 4. iOS & APNs Setup (`GoogleService-Info.plist`)
- **iOS Bundle ID:** `www.arav.grindx` (configured in `flutter_app/ios/Runner.xcodeproj/project.pbxproj`).
1. In Apple Developer Portal -> **Certificates, Identifiers & Profiles -> Keys**, create an **Apple Push Notifications service (APNs)** key (`.p8`) and note your **Key ID** and **Team ID**.
2. In Firebase Console -> **Project Settings -> Cloud Messaging -> Apple app configuration**, upload your `.p8` APNs key (or APNs certificates) along with your Key ID and Team ID.
3. In Firebase Console, click **Add app -> iOS**, enter bundle ID `www.arav.grindx`, and download **`GoogleService-Info.plist`**.
   *(If you previously registered `com.grindx.grindxApp`, register `www.arav.grindx` separately and download the matching `GoogleService-Info.plist`.)*
4. Place it locally at:
   `flutter_app/ios/Runner/GoogleService-Info.plist`
   *(And add it to the Xcode `Runner` target when opening `flutter_app/ios/Runner.xcworkspace` on macOS — kept git-ignored.)*
5. Verify Xcode Runner capabilities (already pre-wired in `Info.plist`, `Runner.entitlements`, and `AppDelegate.swift`):
   - **Push Notifications** capability (`Runner/Runner.entitlements` sets `aps-environment`; set to `production` when archiving for App Store/TestFlight).
   - **Background Modes -> Remote notifications** + **Background fetch** (`Info.plist`).
   - UIScene early `UNUserNotificationCenter` delegate registration (`AppDelegate.swift` + `Runner-Bridging-Header.h`).

---

## 5. Backend Admin Credentials & Render Deployment
1. In Firebase Console -> **Project Settings -> Service accounts -> Firebase Admin SDK**, click **Generate new private key** to download the service-account JSON file. Keep this file private; never commit it to Git.
2. Open your backend service in the [Render Dashboard](https://dashboard.render.com/) -> **Environment**.
3. Add **ONE** of the following secret variable options:
   - **Option A (Recommended):**
     - Key: `FIREBASE_SERVICE_ACCOUNT_JSON`
     - Value: Paste the full minified single-line JSON contents of the downloaded service-account key file.
   - **Option B (Base64-encoded JSON):**
     - Key: `FIREBASE_SERVICE_ACCOUNT_BASE64`
     - Value: Base64-encoded contents of the service-account key file.
   - **Option C (Individual fields):**
     - `FIREBASE_PROJECT_ID`
     - `FIREBASE_CLIENT_EMAIL`
     - `FIREBASE_PRIVATE_KEY` (keep `\n` escaped newlines intact)
4. Click **Save Changes** and trigger **Manual Deploy -> Deploy latest commit** on Render (after pushing backend changes to `main`).
5. Confirm startup logs include:
   `Firebase Admin SDK initialized for project "<your-project-id>".`

---

## 6. Post-Setup End-to-End Verification Checklist
1. Install an Android/iOS build containing `google-services.json` / `GoogleService-Info.plist`.
2. Sign in to a Cloud account inside GRIND-X and grant Notification permission when prompted.
3. Open **Settings -> Preferences & Notifications**: confirm banner reads **`Push Delivery Linked`** (without `"Server Admin credentials pending"`).
4. Tap **Send Test Push** and confirm a real FCM notification arrives in foreground, background, and terminated states.
5. Complete a strength workout and tap the **Workout Complete** push notification to verify routing directly into Workout Details / History.
