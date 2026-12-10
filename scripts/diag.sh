#!/usr/bin/env bash
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }
docker exec "$C" sh -c 'php artisan tinker --execute="
\$kinds = app(App\\Rewards\\RewardKinds::class);
\$all = array_keys(\$kinds->all());
echo \"jenis hadiah terdaftar: \".implode(\", \", \$all).PHP_EOL;
\$k = \$kinds->for(\"badge\");
echo \"badge: tersedia=\".(\$k->available()?\"ya\":\"tidak\").\" | nama=\".\$k->label().PHP_EOL;
echo \"picker: \".json_encode(\$k->selectable()).PHP_EOL;
foreach ([\"daily_prize\",\"weekly_star\",\"level_interval\",\"ranking\",\"milestones\",\"role_reward\",\"super_package\"] as \$s) {
  \$o = app(App\\Rewards\\Rewards::class)->options(\$s);
  echo str_pad(\$s, 15).\" => \".(isset(\$o[\"badge\"]) ? \"ADA (nama: \".\$o[\"badge\"].\")\" : \"tidak ada\").PHP_EOL;
}
echo \"badge di database: \".DB::table(\"badges\")->count().PHP_EOL;
" 2>&1 | tail -15'
