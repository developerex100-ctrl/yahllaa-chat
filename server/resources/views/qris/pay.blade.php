<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta http-equiv="Cache-Control" content="no-store, no-cache, must-revalidate, max-age=0">
    <meta http-equiv="Pragma" content="no-cache">
    <meta http-equiv="Expires" content="0">
    <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
    <meta name="theme-color" content="#1b1035">
    <title>Bayar QRIS · Yahllaa Chat</title>
    <style>
        * { box-sizing: border-box; }
        body {
            margin: 0; min-height: 100vh; padding: 22px 16px 34px;
            font-family: -apple-system, "Segoe UI", Roboto, sans-serif;
            background: radial-gradient(circle at 20% 0%, #2a1550 0%, #1b1035 45%, #120a24 100%);
            color: #fff; display: flex; align-items: flex-start; justify-content: center;
        }
        .card {
            width: 100%; max-width: 420px; background: rgba(255,255,255,.06);
            border: 1px solid rgba(255,255,255,.12); border-radius: 22px;
            padding: 22px 20px 26px; backdrop-filter: blur(8px);
        }
        .brand { display: flex; align-items: center; gap: 10px; margin-bottom: 18px; }
        .brand img { width: 40px; height: 40px; border-radius: 12px; background: #fff; object-fit: contain; padding: 3px; }
        .brand b { font-size: 17px; letter-spacing: .2px; }
        .label { font-size: 12px; text-transform: uppercase; letter-spacing: 1.2px; color: #b9a9e0; margin: 0; }
        .amount { font-size: 30px; font-weight: 800; margin: 6px 0 2px; }
        .meta { font-size: 12px; color: #a998cf; word-break: break-all; }
        .qrbox {
            margin: 18px 0 14px; background: #fff; border-radius: 18px; padding: 14px;
            display: flex; align-items: center; justify-content: center; min-height: 268px;
        }
        .qrbox img, .qrbox canvas, .qrbox svg { width: 240px; height: 240px; display: block; }
        .qrbox .fallback { color: #333; font-size: 12px; text-align: center; }
        .row { display: flex; justify-content: space-between; font-size: 13px; color: #cfc3ea; padding: 5px 0; }
        .row b { color: #fff; font-weight: 600; }
        .row2 { display: flex; gap: 10px; margin: 4px 0 2px; }
        .btn2 { flex: 1; padding: 13px; border-radius: 14px; border: 1px solid rgba(255,255,255,.22); background: rgba(255,255,255,.07); color: #fff; font-size: 14px; font-weight: 700; }
        .steps { margin: 16px 0 0; padding: 14px 16px; background: rgba(255,255,255,.05); border-radius: 14px; font-size: 12.5px; line-height: 1.65; color: #cfc3ea; }
        .steps b { color: #fff; }
        .status { margin-top: 16px; text-align: center; font-size: 13px; color: #b9a9e0; }
        .done { text-align: center; padding: 26px 0 10px; }
        .done .tick { width: 74px; height: 74px; margin: 0 auto 16px; border-radius: 50%; background: #22c55e; display: flex; align-items: center; justify-content: center; font-size: 38px; }
        .done h2 { margin: 0 0 8px; font-size: 21px; }
        .done p { margin: 0; color: #cfc3ea; font-size: 13.5px; line-height: 1.6; }
        .hide { display: none !important; }
    </style>
</head>
<body>
<div class="card">
    <div class="brand">
        <img src="/unduh/app_icon.png" alt="Yahllaa Chat" onerror="this.style.display='none'">
        <b>Yahllaa Chat</b>
    </div>

    <div id="pending" class="{{ $paid ? 'hide' : '' }}">
        <p class="label">Total pembayaran</p>
        <div class="amount">Rp {{ number_format((float) $charge->amount, 0, ',', '.') }}</div>
        <div class="meta">Pesanan {{ $charge->order_id }}</div>

        <div class="qrbox" id="qrbox">
            @if (!empty($charge->qr_url))
                <img src="{{ $charge->qr_url }}" alt="QRIS" id="qrimg">
            @endif
            <div class="fallback {{ empty($charge->qr_url) ? '' : 'hide' }}" id="qrfallback">Menyiapkan kode QR…</div>
        </div>

        <div class="row2">
            <button class="btn2" id="opendana">Bayar lewat DANA</button>
            <button class="btn2" id="saveqr">Simpan QR</button>
        </div>

        <div class="row"><span>Koin diterima</span><b>{{ number_format((int) $charge->coins, 0, ',', '.') }}</b></div>
        <div class="row"><span>Berlaku sampai</span><b id="timer">30:00</b></div>

        <div class="steps">
            <b>Cara bayar:</b> buka aplikasi DANA, GoPay, OVO, atau m-banking apa pun, pilih menu Scan QRIS, lalu arahkan ke kode di atas. Koin masuk otomatis begitu pembayaran berhasil.
        </div>

        <div class="status" id="statusline">Menunggu pembayaran…</div>
    </div>

    <div id="paid" class="done {{ $paid ? '' : 'hide' }}">
        <div class="tick">✓</div>
        <h2>Pembayaran berhasil</h2>
        <p>{{ number_format((int) $charge->coins, 0, ',', '.') }} koin sudah masuk ke akun Anda.<br>Kembali ke aplikasi Yahllaa Chat untuk memakainya.</p>
    </div>
</div>

<script>
    // Chrome di Android menolak skema mentah seperti dana:// kalau tidak yakin aplikasinya ada,
    // jadi sebut paketnya langsung lewat intent://. Kalau DANA belum terpasang, Chrome membuka
    // Play Store, bukan halaman galat.
    function openDanaApp() {
        // Chrome hanya mau menyerahkan ke aplikasi kalau perintahnya menyebut aksi dan kategori
        // peluncur, bukan cuma nama paket. Tanpa itu Chrome menganggap aplikasinya tidak ada dan
        // membuka halaman Play Store-nya.
        var here = encodeURIComponent(window.location.href);
        var url = 'intent://#Intent;package=id.dana'
            + ';action=android.intent.action.MAIN'
            + ';category=android.intent.category.LAUNCHER'
            + ';end;S.browser_fallback_url=' + here;
        var a = document.createElement('a');
        a.href = url;
        a.rel = 'noopener';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
    }

    // Dua tombol untuk HP yang dipakai membayar: membuka aplikasi DANA, atau menyimpan kode QR
    // supaya bisa diambil dari galeri di dalam aplikasi pembayaran.
    (function () {
        var open = document.getElementById('opendana');
        if (open) {
            open.addEventListener('click', function () {
                var opened = false;
                function onHide() { opened = true; }
                document.addEventListener('visibilitychange', onHide);
                openDanaApp();
                setTimeout(function () {
                    document.removeEventListener('visibilitychange', onHide);
                    if (!opened) {
                        document.getElementById('statusline').textContent = 'DANA tidak terbuka. Coba tekan sekali lagi; kalau tetap tidak, tekan Simpan QR lalu pindai dari galeri, atau pakai kartu kirim manual.';
                    }
                }, 1800);
            });
        }

        var save = document.getElementById('saveqr');
        if (save) {
            save.addEventListener('click', function () {
                var canvas = document.querySelector('#qrbox canvas');
                if (canvas) {
                    var a = document.createElement('a');
                    a.href = canvas.toDataURL('image/png');
                    a.download = 'qris-{{ $charge->order_id }}.png';
                    document.body.appendChild(a);
                    a.click();
                    document.body.removeChild(a);
                    document.getElementById('statusline').textContent = 'Gambar tersimpan. Buka aplikasi pembayaran, pilih Scan QRIS, lalu ambil dari galeri.';
                    return;
                }
                var img = document.getElementById('qrimg');
                if (img) {
                    window.open(img.src, '_blank');
                    document.getElementById('statusline').textContent = 'Tekan lama gambar yang terbuka, pilih Simpan gambar, lalu pindai dari galeri.';
                }
            });
        }
    })();
</script>

<script>
(function () {
    var orderId = {{ (int) $charge->id }};
    var qrString = @json($charge->qr_string);
    var qrUrl = @json($charge->qr_url);
    var expiresAt = @json($charge->expires_at);
    var paid = {{ $paid ? 'true' : 'false' }};

    function showPaid() {
        paid = true;
        document.getElementById('pending').classList.add('hide');
        document.getElementById('paid').classList.remove('hide');
    }

    // no image from Midtrans: draw the QR ourselves from the string it gave us
    if (!qrUrl && qrString) {
        var s = document.createElement('script');
        s.src = 'https://cdn.jsdelivr.net/npm/qrcodejs@1.0.0/qrcode.min.js';
        s.onload = function () {
            var box = document.getElementById('qrbox');
            box.innerHTML = '';
            new QRCode(box, { text: qrString, width: 240, height: 240, correctLevel: QRCode.CorrectLevel.M });
        };
        s.onerror = function () {
            document.getElementById('qrfallback').textContent = 'Kode QR tidak bisa dimuat. Muat ulang halaman ini.';
        };
        document.head.appendChild(s);
    }

    if (expiresAt) {
        var end = new Date(String(expiresAt).replace(' ', 'T')).getTime();
        if (!isNaN(end)) {
            setInterval(function () {
                var left = Math.max(0, end - Date.now());
                var m = Math.floor(left / 60000);
                var sec = Math.floor((left % 60000) / 1000);
                var el = document.getElementById('timer');
                if (el) el.textContent = m + ':' + (sec < 10 ? '0' : '') + sec;
            }, 1000);
        }
    }

    function poll() {
        if (paid) return;
        fetch('/pay/' + orderId + '/status', { headers: { 'Accept': 'application/json' } })
            .then(function (r) { return r.json(); })
            .then(function (d) {
                if (d.status === 'paid') { showPaid(); return; }
                if (d.status === 'expire' || d.status === 'cancel' || d.status === 'deny' || d.status === 'failure') {
                    document.getElementById('statusline').textContent = 'Kode QR sudah tidak berlaku. Buat pesanan baru dari aplikasi.';
                    return;
                }
                setTimeout(poll, 4000);
            })
            .catch(function () { setTimeout(poll, 6000); });
    }

    if (!paid) setTimeout(poll, 3000);
})();
</script>
</body>
</html>
