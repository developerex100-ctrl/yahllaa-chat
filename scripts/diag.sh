#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'echo "seller di feature.json: $(grep -c seller /app/Modules/Wallet/feature.json)"; php artisan octane:reload >/dev/null 2>&1; sleep 4; php artisan module:list 2>/dev/null | grep -iE "wallet|voicerooms|music|agenc" | cut -c1-120; echo "---"; curl -s -o /dev/null -w "rooms %{http_code}\n" http://127.0.0.1:8000/api/rooms; curl -s -o /dev/null -w "admin wallet %{http_code}\n" http://127.0.0.1:8000/admin/wallet-settings'
echo "DIAG_SELESAI"
