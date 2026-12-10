#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
T=$(docker exec "$C" sh -c 'cat /tmp/tok.txt 2>/dev/null')
echo "token ada: $([ -n "$T" ] && echo ya || echo tidak)"
for u in "rooms?page=1&filter=all" "v2/badges"; do
  code=$(docker exec "$C" sh -c "curl -s -o /tmp/o.json -w '%{http_code}' -m 20 -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1/api/$u'")
  size=$(docker exec "$C" sh -c 'wc -c < /tmp/o.json')
  echo "GET /api/$u -> HTTP $code, $size byte"
  docker exec "$C" sh -c 'head -c 260 /tmp/o.json; echo'
done
echo "DIAG_SELESAI"
