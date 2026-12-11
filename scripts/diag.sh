#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
T=$(docker exec "$C" sh -c 'cat /tmp/tok.txt 2>/dev/null')
echo "token ada: $([ -n "$T" ] && echo ya || echo tidak)"
for p in /api/v1/vip /api/v1/vip/ /api/v1/vip/gifts; do
  code=$(docker exec "$C" sh -c "curl -s -m 12 -o /tmp/vp.json -w '%{http_code}' -H 'Accept: application/json' -H 'Authorization: Bearer $T' 'https://api.yahllaachat.my.id$p'")
  echo "publik $p -> $code $(docker exec "$C" sh -c 'head -c 70 /tmp/vp.json 2>/dev/null')"
done
echo "DIAG_SELESAI"
