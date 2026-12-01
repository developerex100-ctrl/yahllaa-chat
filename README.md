# Yahllaa Chat — chat application (backend + admin panel + mobile app)

This repository holds the complete source of one white-label product:

- `server/` — Laravel 13 backend (PHP 8.3, Octane/Swoole), MySQL 8, Redis, Pusher Channels for realtime, and the admin panel at `/admin`.
- `app/` — the Flutter application that is built into the APK.

## What the backend base contains

Accounts and sign-in, languages, settings, roles and permissions, notifications, support tickets, bans, and the admin panel.
Extra features are installed as modules under `server/Modules/<Name>/` using `php artisan feature:install <slug>`.
No feature module is installed in this copy.

## Configuring the mobile app

- Application id: `com.yahllaachat.app`, display name: `Yahllaa Chat` (see `app/android/app/build.gradle`, variables `appId` and `appLabel`).
- The API address is not hardcoded; it is passed as a build define:

```
flutter build apk --release --dart-define=API_BASE_URL=https://api.yahllaachat.my.id/api
```

- App name, launcher icon, splash screen, and deep link are baked in at build time; see `server/docs/BRANDING.md`.

## Running the backend

See `docs/DEPLOY-VPS.md` for the Docker Compose steps on a VPS,
and `server/docs/INSTALL.md` for the vendor's reference procedure.

## Key documents

- `server/docs/INSTALL.md` — production install.
- `server/docs/CONFIGURATION.md` — every `.env` variable.
- `server/docs/BRANDING.md` — name, logo, colors, and app identity.
- `server/docs/MODULES.md` — installing optional features.
- `server/docs/REALTIME.md` — Pusher Channels.
- `server/docs/API.md` — API contract used by the app.
