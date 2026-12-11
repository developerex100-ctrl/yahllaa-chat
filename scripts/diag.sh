#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "=== isi onSale di dalam container ==="
docker exec "$C" sh -c 'grep -n "function onSale" -A7 /app/Modules/Mall/Services/EloquentWareCatalog.php | cut -c1-200'
echo "=== isi onSale di host ==="
grep -n "function onSale" -A7 /opt/server/Modules/Mall/Services/EloquentWareCatalog.php 2>/dev/null | cut -c1-200 || echo "host: tidak ada /opt/server"
echo "=== scripts/deploy-server.sh: cara salin ==="
grep -n "rsync\|cp -\|tar\|git pull\|Modules" /opt/server/scripts/deploy-server.sh 2>/dev/null | head -12
echo "DIAG_SELESAI"
