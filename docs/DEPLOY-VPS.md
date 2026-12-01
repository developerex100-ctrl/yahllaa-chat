# Deploy the App Go backend on a VPS

This guide targets a VPS that **already** runs Caddy for other services. The existing Caddy is reused,
so ports 80 and 443 are not bound twice and the running services stay untouched.

## 1. Requirements

1. Docker and Docker Compose installed on the VPS.
2. One subdomain, `api.yahllaachat.com`, with an A record pointing to the VPS IP (`43.156.99.4`).
3. Pusher Channels credentials (app id, key, secret, cluster). To use another realtime provider, see `server/docs/REALTIME.md`.

Quick check on the VPS:

```
docker --version && docker compose version
```

## 2. Get the code

```
git clone https://github.com/exbottod/appgo-chat.git /opt/appgo
cd /opt/appgo/server
cp docker-compose.example.yml docker-compose.yml
cp docker/Caddyfile.app.example Caddyfile
cp .env.example .env
```

## 3. Fill in `.env`

These must be correct before the containers start:

1. `APP_KEY` — output of `php -r "echo 'base64:'.base64_encode(random_bytes(32)).PHP_EOL;"`. An empty value makes every request return 500.
2. `APP_URL=https://api.yahllaachat.com`
3. `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD` — your own values; the MySQL image refuses an empty root password.
4. `PUSHER_APP_ID`, `PUSHER_APP_KEY`, `PUSHER_APP_SECRET`, `PUSHER_APP_CLUSTER`
5. `APP_PANEL_LANG` — leave as shipped until the panel is confirmed working.

Note: `DB_HOST` and `REDIS_HOST` are set by `docker-compose.yml` for the containers,
so the values in `.env` only matter outside Docker.

## 4. Avoid clashing with the Caddy that is already running

The shipped `docker-compose.yml` also starts a Caddy container that binds ports 80 and 443. On this VPS those
ports already belong to the host Caddy, so **remove or stop the `caddy` service in the compose file** and keep the
application container reachable only from the host.

The cleanest option is to add one site block to the existing Caddyfile and reload:

```
api.yahllaachat.com {
    reverse_proxy 127.0.0.1:8000
}
```

If the `appgo-app` container is not published to the host, map it as `127.0.0.1:8000:8000` so only the host
Caddy can reach it.

```
sudo caddy reload --config /etc/caddy/Caddyfile
```

## 5. Start the stack and prepare the database

```
cd /opt/appgo/server
docker compose up -d
docker compose exec appgo-app php artisan migrate --seed
docker compose exec appgo-app php artisan storage:link
```

## 6. Verify

1. `curl -I https://api.yahllaachat.com/api` — must be answered by the application, not 502.
2. Open `https://api.yahllaachat.com/admin` — the admin panel must render.
3. Watch the logs: `docker compose logs -f appgo-app` and `docker compose logs -f appgo-jobs`.

## 7. Once the backend is live

1. Set the name, logo, and colors in the panel: Settings, General Settings, Brand Settings tab.
2. Build the APK with the correct backend address:

```
flutter build apk --release --dart-define=API_BASE_URL=https://api.yahllaachat.com/api
```

3. Change `appId` in `app/android/app/build.gradle` and replace the launcher icon before release.

## Troubleshooting

Reference: `server/docs/INSTALL.md` and `server/docs/TROUBLESHOOTING.md`.
Common symptoms: a 500 page means `APP_KEY` is empty; 502 means Caddy cannot reach the application port;
an empty panel means migrations and seeders have not run.
