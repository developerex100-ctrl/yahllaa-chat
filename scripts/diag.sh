#!/bin/sh
# Diagnosa baca-saja: di mana kode fitur seller koin.
C=appgo-appgo-app-1
echo "== berkas yang menyebut coin_sellers =="
docker exec $C sh -c "grep -rl 'coin_sellers' /app/app /app/Modules /app/routes /app/resources /app/config 2>/dev/null | head -12"
echo "== rute berisi seller =="
docker exec $C sh -c "grep -rn 'seller' /app/routes /app/Modules/*/Routes 2>/dev/null | head -10"
echo "== menu panel =="
docker exec $C sh -c "grep -rln 'seller' /app/resources/views 2>/dev/null | head -8"
