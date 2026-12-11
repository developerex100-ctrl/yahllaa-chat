#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'ls /app/Modules | tr "\n" " "; echo; grep -rln "admin.seller\|seller.save" /app/Modules /app/routes /app/app 2>/dev/null | head -6; echo "---"; ls /app/Modules/Wallet/Routes 2>/dev/null'
echo "DIAG_SELESAI"
