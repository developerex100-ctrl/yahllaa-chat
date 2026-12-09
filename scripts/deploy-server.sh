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

# Taruhan mini game bebas: blok penolakan "amount > 5000000" dibuang dari wallet controller.
# Idempoten: kalau batasnya sudah tidak ada, tidak ada yang diubah.
docker exec "$C" sh -c 'test -f app/Http/Controllers/MiniGameWallet2Controller.php.bak || cp app/Http/Controllers/MiniGameWallet2Controller.php app/Http/Controllers/MiniGameWallet2Controller.php.bak' || true
docker exec "$C" php -r '$f="app/Http/Controllers/MiniGameWallet2Controller.php"; if (!is_file($f)) { echo "controller wallet tidak ada".PHP_EOL; } else { $s=file_get_contents($f); $out=array(); $lewati=false; $dalam=0; $buang=0; foreach (explode("\n",$s) as $b) { if (!$lewati && strpos($b,"amount > 5000000")!==false) { $lewati=true; $dalam=0; $buang++; } if ($lewati) { $dalam += substr_count($b,"{") - substr_count($b,"}"); if ($dalam<=0 && strpos($b,"}")!==false) { $lewati=false; } continue; } $out[]=$b; } if ($buang>0) { file_put_contents($f, implode("\n",$out)); echo "batas taruhan dibuang: ".$buang." blok".PHP_EOL; } else { echo "batas taruhan memang sudah tidak ada".PHP_EOL; } }'
docker exec "$C" php -l app/Http/Controllers/MiniGameWallet2Controller.php || fail "sintaks MiniGameWallet2Controller.php" 25
docker exec "$C" sh -c 'grep -n "5000000\|terlalu besar" app/Http/Controllers/MiniGameWallet2Controller.php || echo "sisa batas: tidak ada"'
docker exec "$C" sh -c 'sed -n "372,390p" app/Http/Controllers/MiniGameWallet2Controller.php'

docker exec "$C" php artisan view:clear || echo "view:clear dilewati"
docker exec "$C" php artisan optimize:clear || echo "optimize:clear dilewati"

if [ "${RESTART:-true}" = "true" ]; then
  docker restart "$C" >/dev/null || fail "restart" 30
  echo "container di-restart"
fi

# Isi papan lucky sekarang juga, tidak perlu menunggu jadwal 15 menit.
docker exec "$C" php artisan ranking:backfill lucky || echo "PERINGATAN: ranking:backfill lucky gagal, jadwal 15 menit tetap jalan"

# Halaman unduh: tulis ulang dari version.json, jangan biarkan daftar versinya kacau.
if [ -d /opt/server/unduh ]; then
  MODE=page bash /tmp/publish-unduh.sh >/dev/null 2>&1 && echo "halaman unduh ditulis ulang" || echo "PERINGATAN: halaman unduh tidak ditulis ulang"
fi

echo "DEPLOY_OK"
