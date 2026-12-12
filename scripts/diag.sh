#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'echo "HASIL batas upload PHP:"; php -r "echo \"upload_max_filesize=\".ini_get(\"upload_max_filesize\").\" post_max_size=\".ini_get(\"post_max_size\").\" max_execution_time=\".ini_get(\"max_execution_time\").\"\n\";"; echo "nginx:"; grep -rh "client_max_body_size" /etc/nginx 2>/dev/null | head -3; echo "log error 3 terakhir:"; f=$(ls -t storage/logs/laravel*.log | head -1); grep -nE "^\[20[0-9-]+ [0-9:]+\] [a-z]+\.ERROR" "$f" | tail -3 | cut -c1-220'
echo "DIAG_SELESAI"
