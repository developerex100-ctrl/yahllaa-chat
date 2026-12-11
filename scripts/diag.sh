#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'echo "HASIL ukuran model: $(wc -c < Modules/Vip/Models/VipWare.php) byte, booted: $(grep -c booted Modules/Vip/Models/VipWare.php)"; echo "controller: $(grep -c "color_1" Modules/Vip/Admin/VipWareController.php) baris color_1"; ls -la --time-style=full-iso Modules/Vip/Models/VipWare.php Modules/Vip/Admin/VipWareController.php | cut -c1-130'
echo "DIAG_SELESAI"
