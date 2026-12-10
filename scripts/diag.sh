#!/bin/sh
# Diagnosa baca-saja: rute dan menu fitur seller.
C=appgo-appgo-app-1
echo "== rute Seller (case-insensitive) =="
docker exec $C sh -c "grep -rni 'seller' /app/routes /app/Modules/*/Routes 2>/dev/null | grep -v 'best sellers' | head -14"
echo "== metode di controller =="
docker exec $C sh -c "grep -n 'public function' /app/app/Http/Controllers/SellerApiController.php | head -12"
docker exec $C sh -c "grep -n 'public function' /app/app/Http/Controllers/SellerAdminController.php | head -12"
echo "== view seller =="
docker exec $C sh -c "grep -rli 'seller' /app/resources/views 2>/dev/null | head -8"
