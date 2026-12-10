#!/usr/bin/env bash
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }
docker exec "$C" sh -c 'php artisan tinker --execute="
use Modules\\Badges\\Support\\Badges;
\$uid = (int) DB::table(\"users\")->orderBy(\"id\")->value(\"id\");
echo \"user uji: \".\$uid.PHP_EOL;
\$bid = DB::table(\"badges\")->insertGetId([\"name\"=>\"Test Badge\",\"priority\"=>1,\"default_days\"=>7,\"created_at\"=>now(),\"updated_at\"=>now()]);
echo \"lencana uji dibuat: id \".\$bid.PHP_EOL;
echo \"kirim 3 hari: \".(Badges::award(\$uid, \$bid, 3, \"admin\") ? \"berhasil\" : \"gagal\").PHP_EOL;
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"baris: \".(\$r? \"ada | expires \".\$r->expires_at.\" | source \".\$r->source.\" | shown \".\$r->shown : \"tidak ada\").PHP_EOL;
Badges::award(\$uid, \$bid, 2, \"admin\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"setelah kirim 2 hari lagi: expires \".\$r->expires_at.PHP_EOL;
Badges::award(\$uid, \$bid, null, \"admin\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"setelah kirim selamanya: expires \".var_export(\$r->expires_at, true).PHP_EOL;
echo \"jumlah baris user+lencana ini: \".DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->count().PHP_EOL;
DB::table(\"badge_users\")->where(\"badge_id\",\$bid)->delete();
DB::table(\"badges\")->where(\"id\",\$bid)->delete();
echo \"data uji dibersihkan: \".DB::table(\"badges\")->count().\" lencana tersisa\".PHP_EOL;
" 2>&1 | tail -12'
