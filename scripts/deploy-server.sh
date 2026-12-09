#!/usr/bin/env bash
# Menyalin berkas server yang berubah ke container aplikasi di VPS.
# Dijalankan dari GitHub Actions setelah berkasnya di-scp ke /tmp.
set -u

C="${CONTAINER:-appgo-appgo-app-1}"

fail() { echo "GAGAL: $1"; exit "$2"; }

docker inspect "$C" >/dev/null 2>&1 || fail "container $C tidak ada" 10

docker cp /tmp/LuckyGift.php "$C:/app/app/Lucky/LuckyGift.php" || fail "salin LuckyGift.php" 11
docker cp /tmp/LuckyGiftAdminController.php "$C:/app/app/Http/Controllers/LuckyGiftAdminController.php" || fail "salin controller" 12
docker cp /tmp/lucky-index.blade.php "$C:/app/resources/views/lucky/index.blade.php" || fail "salin view panel" 13

# Papan ranking "lucky": produsen angkanya dari tabel putaran modul LuckyCashback, didaftarkan di AppServiceProvider.
# Provider lama disimpan dulu; kalau yang baru ditolak php -l, versi lama dikembalikan dan deploy berhenti.
# Chip taruhan Greedy: berkas gayanya dulu terhapus waktu halaman dikembalikan ke aslinya, jadi tombol bet jadi kotak.
# Berkas ini dipasang lagi dan tautannya disisipkan sekali saja (kalau belum ada).
docker cp /tmp/gk-chip.css "$C:/app/public/mini-game/greedy/gk-chip.css" || fail "salin gk-chip.css" 16
docker exec "$C" sh -c 'chown www-data:www-data /app/public/mini-game/greedy/gk-chip.css; chmod 644 /app/public/mini-game/greedy/gk-chip.css'
docker exec "$C" php -r '$f="/app/public/mini-game/greedy/index.html"; if (is_file($f)) { $h=file_get_contents($f); if (strpos($h,"gk-chip.css")===false) { $h=str_replace("</head>", "  <link rel=\"stylesheet\" href=\"./gk-chip.css?v=2\" />\n</head>", $h); echo "tautan chip ditambahkan".PHP_EOL; } else { $h=preg_replace("/gk-chip\\.css\\?v=\\d+/", "gk-chip.css?v=2", $h); file_put_contents($f,$h); echo "versi tautan chip diperbarui".PHP_EOL; } if (strpos($h,"gk-chip.css")!==false) { file_put_contents($f,$h); } } else { echo "halaman greedy tidak ada".PHP_EOL; }'

docker exec "$C" sh -c 'cp -f app/Providers/AppServiceProvider.php app/Providers/AppServiceProvider.php.bak 2>/dev/null || true'
docker cp /tmp/LuckyCashbackRankingHistory.php "$C:/app/app/Support/LuckyCashbackRankingHistory.php" || fail "salin LuckyCashbackRankingHistory.php" 14
docker cp /tmp/AppServiceProvider.php "$C:/app/app/Providers/AppServiceProvider.php" || fail "salin AppServiceProvider.php" 15

docker exec "$C" php -l app/Lucky/LuckyGift.php || fail "sintaks LuckyGift.php" 21
docker exec "$C" php -l app/Http/Controllers/LuckyGiftAdminController.php || fail "sintaks controller" 22
docker exec "$C" php -l app/Support/LuckyCashbackRankingHistory.php || fail "sintaks LuckyCashbackRankingHistory.php" 23
if ! docker exec "$C" php -l app/Providers/AppServiceProvider.php; then
  docker exec "$C" sh -c 'mv -f app/Providers/AppServiceProvider.php.bak app/Providers/AppServiceProvider.php'
  fail "sintaks AppServiceProvider.php (versi lama dikembalikan)" 24
fi

docker exec "$C" php artisan view:clear || echo "view:clear dilewati"
docker exec "$C" php artisan optimize:clear || echo "optimize:clear dilewati"

if [ "${RESTART:-true}" = "true" ]; then
  docker restart "$C" >/dev/null || fail "restart" 30
  echo "container di-restart"
fi

# Isi papan lucky sekarang juga, tidak perlu menunggu jadwal 15 menit.
docker exec "$C" php artisan ranking:backfill lucky || echo "PERINGATAN: ranking:backfill lucky gagal, jadwal 15 menit tetap jalan"

echo "DEPLOY_OK"
