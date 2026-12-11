#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'mkdir -p Modules/VoiceRooms/Tests; echo PD9waHAKCmRlY2xhcmUoc3RyaWN0X3R5cGVzPTEpOwoKbmFtZXNwYWNlIE1vZHVsZXNcVm9pY2VSb29tc1xUZXN0czsKCnVzZSBUZXN0c1xUZXN0Q2FzZTsKCi8qKiBUaGUgbW9kdWxlJ3Mgb3duIHNtb2tlIHRlc3QsIHNvIGl0cyBidWlsZCBjYW4gYmUgc2lnbmVkIGJ5IHRoZSBzZXJ2ZXIgb3duZXIuICovCmNsYXNzIFZvaWNlUm9vbXNTbW9rZVRlc3QgZXh0ZW5kcyBUZXN0Q2FzZQp7CiAgICBwdWJsaWMgZnVuY3Rpb24gdGVzdF90aGVfbW9kdWxlX2lzX2luc3RhbGxlZCgpOiB2b2lkCiAgICB7CiAgICAgICAgJHRoaXMtPmFzc2VydFRydWUoY2xhc3NfZXhpc3RzKFxNb2R1bGVzXFZvaWNlUm9vbXNcUHJvdmlkZXJzXFZvaWNlUm9vbXNTZXJ2aWNlUHJvdmlkZXI6OmNsYXNzKSk7CiAgICB9Cn0K | base64 -d > Modules/VoiceRooms/Tests/VoiceRoomsSmokeTest.php; wc -c < Modules/VoiceRooms/Tests/VoiceRoomsSmokeTest.php; php -l Modules/VoiceRooms/Tests/VoiceRoomsSmokeTest.php | tail -1'
echo "=== tanda tangan lokal ==="
docker exec "$C" sh -c 'FEATURE_LOCAL_SIGNING_KEY=/var/local/keys/local-signing.key php artisan feature:catalogue voice_rooms --sign-local 2>&1 | tail -4'
echo "=== registry ulang ==="
docker exec "$C" sh -c 'php artisan feature:clear >/dev/null 2>&1; php artisan feature:cache 2>&1 | tail -3; php artisan cache:clear >/dev/null 2>&1'
docker exec "$C" sh -c 'php artisan module:list 2>/dev/null | grep -iE "voicerooms|emoji|music" | head -4'
echo "=== rute rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=rooms 2>/dev/null | tail -3'
echo "DIAG_SELESAI"
