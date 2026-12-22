# Mobile app: push, app links and forced updates

What the owner sets up outside the code so the Flutter app's notifications, links and update checks work.

## Push notifications (FCM)

1. Firebase console → create a project (one for staging and production is fine) → add two Android apps:
   `com.yekkola.app` and `com.yekkola.app.staging`.
2. Project settings → Service accounts → generate a private key. On the API (Laravel Cloud), set
   `PUSH_DRIVER=fcm`, `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY` (line breaks written as `\n`).
3. For each Android app, copy from its `google-services.json`: `current_key` (API key), `mobilesdk_app_id`
   (app ID), `project_number` (sender ID) and `project_id`. Build the app with them:

   ```sh
   flutter build appbundle --flavor production \
     --dart-define=FIREBASE_API_KEY=… --dart-define=FIREBASE_APP_ID=… \
     --dart-define=FIREBASE_MESSAGING_SENDER_ID=… --dart-define=FIREBASE_PROJECT_ID=…
   ```

   In CI, keep them as repository secrets. These values identify the app; they are not secrets in the strict
   sense, but keep them out of the repository so staging and production stay separate.
4. Without these values the app builds and runs with push turned off (in-app notifications and download notices
   still work).

Check: sign in on a phone, then in the back office trigger something that notifies that account (e.g. answer one
of its lesson questions). The push opens the lesson's questions.

## Android App Links

1. Play Console → the app → App integrity → copy the SHA-256 fingerprints of the **app signing key** and the
   **upload key** (and of the debug key for staging tests: `keytool -list -v -keystore ~/.android/debug.keystore`).
2. On the web app (Laravel Cloud → `yekkola-web`), set `ANDROID_APP_FINGERPRINTS` to them, comma-separated, and
   redeploy. `https://yekkola.com/.well-known/assetlinks.json` then trusts the production app
   (`ANDROID_APP_PACKAGES` adds `com.yekkola.app.staging` for staging tests).
3. Android verifies the links when the app is installed. Check with
   `adb shell pm get-app-links com.yekkola.app` (state `verified`).

The host is `yekkola.com` for both flavors (`webHost` per flavor in `mobile/android/app/build.gradle.kts`, and
`AppConfig`'s web hosts; `WEB_HOST` dart-define overrides the app side). Change both if the website moves.

## Forced update

Back office → Settings → **Mobile app**: minimum Android and iOS versions (`x.y.z`, `0.0.0` = every version) and
the store links. Raise a minimum only after the new version is live in the store: older apps then show only the
update screen. Apps check at launch and whenever they come back to the foreground; only an online answer turns
the screen on, so an offline student keeps watching their downloads.
