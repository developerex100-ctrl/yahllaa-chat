#!/bin/sh
# Diagnosa baca-saja: setelan kurva dan putaran terakhir.
C=appgo-appgo-app-1
run() { docker exec $C php artisan tinker --execute="$1" 2>/dev/null; }

echo "== setelan kurva =="
run "foreach (['lucky_cashback_tiers','lucky_cashback_tilt','lucky_cashback_return_percent','lucky_cashback_combo_seconds'] as \$k) echo \$k.' = '.settings()->get(\$k).PHP_EOL;"

echo "== putaran terakhir =="
run "foreach (DB::table('f_lucky_cashback__rounds')->orderByDesc('id')->limit(8)->get() as \$r) echo 'id '.\$r->id.' | harga '.\$r->gift_price.' | qty '.\$r->number.' | penerima '.\$r->receivers_count.' | biaya '.\$r->cost.' | x'.\$r->multiplier.' | menang '.\$r->win.PHP_EOL;"
