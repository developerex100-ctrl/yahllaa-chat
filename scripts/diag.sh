#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'echo "HASIL model di server:"; sed -n "8,22p" Modules/Vip/Models/VipWare.php | cut -c1-110; ls -la Modules/Vip/Models/VipWare.php; php -r "echo opcache_get_status(false)[\"opcache_enabled\"] ? \"opcache on\\n\" : \"opcache off\\n\";" 2>&1 | head -1'
echo "DIAG_SELESAI"
