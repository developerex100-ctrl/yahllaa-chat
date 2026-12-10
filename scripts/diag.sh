#!/bin/sh
# Diagnosa baca-saja untuk lucky cashback.
C=appgo-appgo-app-1
run() { docker exec $C php artisan tinker --execute="$1" 2>/dev/null; }

echo "== putaran terakhir =="
run "foreach (DB::table('f_lucky_cashback__rounds')->orderByDesc('id')->limit(10)->get() as \$r) echo 'id '.\$r->id.' | harga '.\$r->gift_price.' | qty '.\$r->number.' | penerima '.\$r->receivers_count.' | biaya '.\$r->cost.' | x'.\$r->multiplier.' | menang '.\$r->win.' | dasar '.\$r->base_win.PHP_EOL;"
