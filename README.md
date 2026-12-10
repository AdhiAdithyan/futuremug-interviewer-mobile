# Futuremug Panel App

Flutter app (Android + iOS) for futuremug interview panel members: receive
interview requests by push, accept a slot or decline, confirm attendance
30 minutes before, and join the interview in the browser.

Built against **Panel App API v1** (28 Nov 2026) and the UI/UX spec (Parts 1–14).

Stack: Flutter · Riverpod · go_router · Dio · flutter_secure_storage · Firebase Cloud Messaging.

## Getting started

```bash
flutter pub get
flutter run --flavor qa                                  # staging: https://newdev.futuremug.com/v1/api/panel
flutter run --flavor live                                # prod: https://futuremug.co.in/v1/api/panel
flutter run --flavor qa --dart-define=APP_ENV=mock       # mock API (no backend needed)
```

Android has two flavors, `qa` and `live`, and `--flavor` is required. Both keep
the app ID `com.softland.fip`, so only one can be installed on a device at a
time; the QA build shows as **Futuremug Panel QA** on the launcher.

iOS has the same two flavors, as the Xcode schemes `qa` and `live` (build
configurations `Debug-qa`, `Release-live` and so on, set up in
`ios/Flutter/*-qa.xcconfig` and `*-live.xcconfig`). Both keep the bundle ID
`com.softland.fip`, and the QA build shows as **Futuremug Panel QA** on the
home screen. On iOS `--flavor` is optional: without it the `Runner` scheme
builds and talks to staging.
`APP_ENV` (and `API_BASE_URL`) override the backend the flavor picks.

| `APP_ENV` | Backend |
| --- | --- |
| `mock` | In-app fake of API v1. A **MOCK** banner shows in the corner. Push is off. |
| `staging` (`qa` flavor) | `https://newdev.futuremug.com/v1/api/panel` |
| `prod` (`live` flavor) | `https://futuremug.co.in/v1/api/panel` (or override with `API_BASE_URL`) |

### Building QA and LIVE APKs

To build release APKs for both QA and LIVE environments simultaneously, run the included script:

```bash
./build_apks.sh
```

Or build them manually:
- **QA APK**: `flutter build apk --release --flavor qa` → `FuturemugPanel_v<version>_qa.apk`
- **LIVE APK**: `flutter build apk --release --flavor live` → `FuturemugPanel_v<version>_live.apk`

### Building QA and LIVE IPAs

On a Mac signed in to the Runner target's Apple team in Xcode, run:

```bash
./build_ipas.sh
```

Or build them manually with `flutter build ipa --release --flavor qa` (or
`live`). The script copies them to
`build/ios/ipa/FuturemugPanel_v<version>_<flavor>.ipa`.

### Mock mode try-outs

| Do this | Result |
| --- | --- |
| Sign in with any email + password | Dashboard |
| Password `wrong` | "Incorrect email or password" |
| Request **#41**, 3:00 PM slot | Greyed out with a clash message |
| Accept request **#42** | 409 `already_taken`: removed from the list |
| Interview **Android Developer** (starts in 25 min) | Confirm / Can't join buttons |

## Firebase setup (push) — required for staging / prod

1. Get from futuremug: `google-services.json` and `GoogleService-Info.plist`.
2. Put them in `android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist`
   (add the plist to the Runner target in Xcode).
3. Xcode → Runner → Signing & Capabilities: add **Push Notifications** and
   **Background Modes → Remote notifications** (the Info.plist key is already set).
4. futuremug uploads the APNs auth key (.p8) to their Firebase project.

Without these files the app still builds and runs; push is simply off.

## How the app maps to API v1

| Screen | Endpoints |
| --- | --- |
| Splash | `GET /app-version` (blocks the app when `force_update`) |
| Login | `POST /auth/login` (email, password, device_id, platform, app_version, device_name, fcm_token) |
| Dashboard / Profile | `GET /me` |
| Requests | `GET /requests`, `GET /requests/{id}`, `POST …/accept` (`slot_start`), `POST …/decline` (`reason`) |
| Interviews | `GET /interviews?filter=upcoming\|today\|completed&page=`, `GET /interviews/{id}`, `POST …/confirm` (`response`, `reason`) |
| Notifications | `GET /notifications?limit=&before_id=`, `POST /notifications/read` |
| Settings | `POST` / `DELETE /devices/push-token`, `POST /auth/logout` |

* **Sessions:** access token 24 h, refresh token 90 days, both in Keychain/Keystore.
  `401 token_expired` → `POST /auth/refresh` and retry once; any other 401 → login.
* **Errors:** the envelope's `error.message` is shown as-is. `409` (`already_taken`,
  `slot_clash`, `too_late`) refreshes the list.
* **Push types:** `new_request` / `request_updated` → request detail;
  `confirm_attendance` → interview detail; silent `request_closed` → removed from the list.
* **Join:** `join_url` opens in the system browser (not a WebView) so camera and mic work.
* **Search / filter / sort** run on the device (the API has no parameters for them).

### Not in Phase 1 (no API yet)

Forgot / change password, profile editing, earnings, availability calendar.

## Project structure

```
lib/
  main.dart                 start-up: Firebase, device id, ProviderScope
  app.dart                  MaterialApp, push handling, refresh on resume
  core/
    config/                 environments, device identity
    network/                Dio client, envelope, errors, auth/refresh, mock API
    push/                   FCM + local notifications (panel_alerts channel)
    router/                 routes, redirect rules, bottom navigation
    security/               secure storage
    theme/  utils/
  features/
    app_version/            version check, force update screen
    authentication/         login, session, /me
    dashboard/
    requests/               list, detail, accept / decline
    interviews/             list (tabs, paging), detail, confirm, join
    notifications/          inbox
    profile/                profile, settings
  shared/widgets/           buttons, chips, empty / error / loading states
test/                       redirect rules, API errors, models, mock flows, widget test
```

## Checks

```bash
flutter analyze
flutter test
```
