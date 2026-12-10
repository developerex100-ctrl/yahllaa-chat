#!/usr/bin/env bash
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }
docker exec "$C" sh -c 'php artisan tinker --execute="
use Modules\\Badges\\Support\\Badges;
\$uid = (int) DB::table(\"users\")->orderBy(\"id\")->value(\"id\");
\$bid = DB::table(\"badges\")->insertGetId([\"name\"=>\"Test Badge\",\"priority\"=>1,\"default_days\"=>7,\"image\"=>\"\",\"image_type\"=>\"\",\"created_at\"=>now(),\"updated_at\"=>now()]);
echo \"user \".\$uid.\" | lencana uji \".\$bid.PHP_EOL;
echo \"kirim 3 hari: \".(Badges::award(\$uid, \$bid, 3, \"admin\") ? \"berhasil\" : \"gagal\").PHP_EOL;
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"baris: \".(\$r? \"ada | expires \".\$r->expires_at.\" | source \".\$r->source.\" | shown \".\$r->shown : \"TIDAK ADA\").PHP_EOL;
Badges::award(\$uid, \$bid, 2, \"admin\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"tambah 2 hari: expires \".\$r->expires_at.PHP_EOL;
Badges::award(\$uid, \$bid, null, \"admin\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"kirim selamanya: expires \".var_export(\$r->expires_at, true).PHP_EOL;
echo \"baris ganda: \".DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->count().PHP_EOL;
echo \"lepas: \".(Badges::revoke(\$uid, \$bid) ? \"berhasil\" : \"gagal\").PHP_EOL;
DB::table(\"badges\")->where(\"id\",\$bid)->delete();
echo \"sisa lencana: \".DB::table(\"badges\")->count().PHP_EOL;
" 2>&1 | tail -10'
