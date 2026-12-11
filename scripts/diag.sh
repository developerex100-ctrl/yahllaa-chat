#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'php -r "\$s=json_decode(file_get_contents(\"/app/storage/app/modules_statuses.json\"),true); foreach(\$s as \$k=>\$v){ echo \$k.\"=\".var_export(\$v,true).\"  \"; }" 2>&1 | fold -w 200 | head -6'
echo "=== rute rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=rooms 2>/dev/null | head -10'
echo "DIAG_SELESAI"
