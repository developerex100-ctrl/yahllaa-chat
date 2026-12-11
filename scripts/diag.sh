#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'echo "HASIL susunan:"; ls -d Modules/Vip/Vip 2>/dev/null; find Modules/Vip -name VipWare.php -exec sh -c "echo \$1 \$(wc -c < \$1)" _ {} \;; echo "--- di host:"'
wc -c /tmp/vipmod/Vip/Models/VipWare.php 2>&1 | head -1
echo "DIAG_SELESAI"
