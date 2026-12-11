#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'php -l Modules/Vip/Admin/VipWareController.php; for p in admin/vip-wares admin/vip-wares/create admin/vip-wares/1/edit; do curl -s -o /dev/null -w "$p %{http_code}\n" http://127.0.0.1:8000/$p; done; tail -n 3 storage/logs/laravel-$(date +%Y-%m-%d).log 2>/dev/null | cut -c1-200'
echo "DIAG_SELESAI"
