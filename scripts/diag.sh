#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'diff -u /app/base112/server/app/Admin/Support/BasePermissions.php /app/app/Admin/Support/BasePermissions.php | head -60; echo "=== ukuran ==="; wc -l /app/base112/server/app/Admin/Support/BasePermissions.php /app/app/Admin/Support/BasePermissions.php'
echo "DIAG_SELESAI"
