#!/usr/bin/env bash
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker exec "$C" sh -c 'php artisan tinker --execute="
use Modules\\Badges\\Support\\Badges;
\$uid = (int) DB::table(\"users\")->orderBy(\"id\")->value(\"id\");
\$bid = DB::table(\"badges\")->insertGetId([\"name\"=>\"Test Badge\",\"priority\"=>1,\"default_days\"=>7,\"image\"=>\"\",\"image_type\"=>\"\",\"created_at\"=>now(),\"updated_at\"=>now()]);
Badges::award(\$uid, \$bid, 3, \"admin\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"3 hari -> expires \".\$r->expires_at.PHP_EOL;
Badges::award(\$uid, \$bid, 0, \"admin\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"kirim 0 (selamanya) -> expires \".var_export(\$r->expires_at, true).PHP_EOL;
Badges::award(\$uid, \$bid, 5, \"prize:daily_prize\");
\$r = DB::table(\"badge_users\")->where(\"user_id\",\$uid)->where(\"badge_id\",\$bid)->first();
echo \"hadiah 5 hari di atas yang selamanya -> expires \".var_export(\$r->expires_at, true).\" | source \".\$r->source.PHP_EOL;
echo \"baris: \".DB::table(\"badge_users\")->where(\"badge_id\",\$bid)->count().PHP_EOL;
DB::table(\"badge_users\")->where(\"badge_id\",\$bid)->delete();
DB::table(\"badges\")->where(\"id\",\$bid)->delete();
echo \"dibersihkan, sisa \".DB::table(\"badges\")->count().PHP_EOL;
" 2>&1 | tail -8'
