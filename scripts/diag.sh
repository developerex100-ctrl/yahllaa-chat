#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'echo "HASIL modul gambar:"; php -r "foreach ([\"gd\",\"imagick\",\"zip\",\"fileinfo\"] as \$m) { echo \$m.\": \".(extension_loaded(\$m)?\"ada\":\"tidak ada\").PHP_EOL; } echo \"gd webp: \".(function_exists(\"imagecreatefromwebp\")?\"ada\":\"tidak\").PHP_EOL;"; echo "versi php: $(php -r "echo PHP_VERSION;")"'
echo "DIAG_SELESAI"
