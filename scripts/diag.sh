#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
T=$(docker exec "$C" sh -c 'cat /tmp/tok.txt 2>/dev/null')
for p in /api/v1/vip /api/v1/vip/ /api/v1/vip/gifts; do
  code=$(docker exec "$C" sh -c "curl -s -m 10 -o /tmp/vo.json -w '%{http_code}' -H 'Accept: application/json' -H 'Authorization: Bearer $T' 'http://127.0.0.1:8000$p'")
  body=$(docker exec "$C" sh -c 'head -c 90 /tmp/vo.json 2>/dev/null')
  echo "$p -> $code $body"
done
echo "DIAG_SELESAI"
