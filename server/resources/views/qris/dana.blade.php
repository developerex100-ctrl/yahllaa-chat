<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta http-equiv="Cache-Control" content="no-store, no-cache, must-revalidate, max-age=0">
    <meta http-equiv="Pragma" content="no-cache">
    <meta http-equiv="Expires" content="0">
    <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
    <meta name="theme-color" content="#1b1035">
    <title>Bayar QRIS DANA · Yahllaa Chat</title>
    <style>
        * { box-sizing: border-box; }
        body {
            margin: 0; min-height: 100vh; padding: 22px 16px 34px;
            font-family: -apple-system, "Segoe UI", Roboto, sans-serif;
            background: radial-gradient(circle at 20% 0%, #2a1550 0%, #1b1035 45%, #120a24 100%);
            color: #fff; display: flex; align-items: flex-start; justify-content: center;
        }
        .card { width: 100%; max-width: 420px; background: rgba(255,255,255,.06); border: 1px solid rgba(255,255,255,.12); border-radius: 22px; padding: 22px 20px 24px; }
        .brand { display: flex; align-items: center; gap: 10px; margin-bottom: 18px; }
        .brand img { width: 40px; height: 40px; border-radius: 12px; background: #fff; object-fit: contain; padding: 3px; }
        .brand b { font-size: 17px; }
        .label { font-size: 12px; text-transform: uppercase; letter-spacing: 1.2px; color: #b9a9e0; margin: 0; }
        .amount { font-size: 32px; font-weight: 800; margin: 6px 0 2px; }
        .meta { font-size: 12px; color: #a998cf; }
        .qrbox { margin: 18px 0 12px; background: #fff; border-radius: 18px; padding: 14px; display: flex; align-items: center; justify-content: center; min-height: 264px; }
        .qrbox img, .qrbox canvas { width: 236px; height: 236px; display: block; }
        .warn { margin: 12px 0; padding: 12px 14px; border-radius: 14px; background: rgba(250,204,21,.14); border: 1px solid rgba(250,204,21,.35); font-size: 12.5px; line-height: 1.6; color: #fde68a; }
        .steps { margin: 12px 0 0; padding: 12px 14px; background: rgba(255,255,255,.05); border-radius: 14px; font-size: 12.5px; line-height: 1.65; color: #cfc3ea; }
        .steps b { color: #fff; }
        .btn { display: block; width: 100%; margin-top: 16px; padding: 15px; border: 0; border-radius: 16px; background: #7c3aed; color: #fff; font-size: 15px; font-weight: 700; }
        .btn[disabled] { opacity: .55; }
        .manual { margin: 14px 0 2px; padding: 14px; border-radius: 16px; background: rgba(255,255,255,.06); border: 1px solid rgba(255,255,255,.14); text-align: left; }
        .manual-title { font-size: 11.5px; letter-spacing: .06em; text-transform: uppercase; opacity: .65; font-weight: 700; }
        .manual-row { font-size: 16.5px; font-weight: 800; margin-top: 7px; }
        .manual-row.mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: .02em; }
        .manual-note { font-size: 12px; opacity: .75; margin-top: 9px; line-height: 1.55; }
        .row2 { display: flex; gap: 10px; margin-top: 10px; }
        .btn2 { flex: 1; padding: 13px; border-radius: 14px; border: 1px solid rgba(255,255,255,.22); background: rgba(255,255,255,.07); color: #fff; font-size: 14px; font-weight: 700; }
        .status { margin-top: 14px; text-align: center; font-size: 13px; color: #b9a9e0; line-height: 1.6; }
        .done { text-align: center; padding: 24px 0 8px; }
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

    <div id="pending">
        <p class="label">Bayar tepat sebesar</p>
        <div class="amount">Rp {{ number_format((float) $charge->amount, 0, ',', '.') }}</div>
        <div class="meta">Pesanan DANA-{{ $charge->coin_log_id }} · {{ number_format((int) $charge->coins, 0, ',', '.') }} koin</div>

        @if ($danaNumber !== '')
        <div class="manual">
            <div class="manual-title">Atau kirim langsung ke DANA</div>
            <div class="manual-row">{{ $danaName !== '' ? $danaName : 'Yahllaa Chat' }}</div>
            <div class="manual-row mono" id="dnumber">{{ $danaNumber }}</div>
            <div class="manual-row mono" id="damount">{{ number_format((float) $charge->amount, 0, '', '') }}</div>
            <div class="row2">
                <button class="btn2" id="copynum">Salin nomor</button>
                <button class="btn2" id="copyamt">Salin nominal</button>
            </div>
            <div class="manual-note">Buka DANA, pilih Kirim, tempel nomor di atas, lalu tempel nominalnya persis. Setelah itu tekan tombol di bawah.</div>
        </div>
        @endif

        <div class="qrbox" id="qrbox"></div>

        <div class="warn">
            Nominal sudah tercetak di dalam kode. Begitu discan, DANA akan menampilkan <b>Rp {{ number_format((float) $charge->amount, 0, ',', '.') }}</b> sendiri. Pastikan angka di layar DANA sama persis sebelum membayar, jangan diubah.
        </div>

        @if ($danaNumber !== '' || $danaName !== '')
            <div class="steps">
                <b>Tujuan:</b> {{ $danaName !== '' ? $danaName : 'Yahllaa Chat' }}{{ $danaNumber !== '' ? ' · ' . $danaNumber : '' }}
            </div>
        @endif

        <div class="steps">
            <b>Cara bayar:</b> buka DANA, pilih Scan QRIS, arahkan ke kode di atas. Nominal dan nama merchant akan muncul otomatis, tinggal bayar. Setelah berhasil, tekan tombol di bawah.
        </div>

        <button class="btn" id="submit">Saya sudah bayar</button>
        <div class="row2">
            <button class="btn2" id="saved">Simpan QR</button>
            <button class="btn2" id="opendana">Bayar lewat DANA</button>
        </div>
        <div class="status" id="statusline">Koin masuk setelah admin memeriksa pembayaran Anda.</div>
    </div>

    <div id="done" class="done hide">
        <div class="tick">✓</div>
        <h2 id="doneTitle">Pembayaran diterima</h2>
        <p id="doneText">Koin sudah masuk ke akun Anda. Kembali ke aplikasi Yahllaa Chat.</p>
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

(function () {
    var orderId = {{ (int) $charge->coin_log_id }};
    var payload = @json($payload);
    var status = @json($charge->status);

    function render() {
        var s = document.createElement('script');
        s.src = 'https://cdn.jsdelivr.net/npm/qrcodejs@1.0.0/qrcode.min.js';
        s.onload = function () {
            var box = document.getElementById('qrbox');
            box.innerHTML = '';
            new QRCode(box, { text: payload, width: 236, height: 236, correctLevel: QRCode.CorrectLevel.M });
        };
        s.onerror = function () {
            document.getElementById('qrbox').textContent = 'Kode QR tidak bisa dimuat. Muat ulang halaman.';
        };
        document.head.appendChild(s);
    }

    function showDone(title, text) {
        document.getElementById('pending').classList.add('hide');
        document.getElementById('done').classList.remove('hide');
        document.getElementById('doneTitle').textContent = title;
        document.getElementById('doneText').textContent = text;
    }

    function applyState(value) {
        status = value;
        if (value === 'paid') {
            showDone('Pembayaran diterima', 'Koin sudah masuk ke akun Anda. Kembali ke aplikasi Yahllaa Chat.');
            return true;
        }
        if (value === 'waiting') {
            document.getElementById('submit').disabled = true;
            document.getElementById('submit').textContent = 'Menunggu persetujuan admin';
            document.getElementById('statusline').textContent = 'Pembayaran Anda sedang diperiksa. Halaman ini akan berubah sendiri begitu koin masuk.';
            return false;
        }
        if (value === 'rejected') {
            document.getElementById('submit').disabled = true;
            document.getElementById('statusline').textContent = 'Pesanan ini ditolak. Hubungi admin kalau menurut Anda ini keliru.';
            return true;
        }
        return false;
    }

    if (status === 'paid' || status === 'waiting' || status === 'rejected') {
        if (!applyState(status)) render();
    } else {
        render();
    }

    function copyText(text, okMessage) {
        function done() { document.getElementById('statusline').textContent = okMessage; }
        if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).then(done).catch(function () {});
            return;
        }
        var area = document.createElement('textarea');
        area.value = text;
        document.body.appendChild(area);
        area.select();
        try { document.execCommand('copy'); done(); } catch (e) {}
        document.body.removeChild(area);
    }

    var copyNum = document.getElementById('copynum');
    if (copyNum) {
        copyNum.addEventListener('click', function () {
            copyText(document.getElementById('dnumber').textContent.trim(), 'Nomor DANA tersalin. Buka DANA, pilih Kirim, tempel nomornya.');
        });
        document.getElementById('copyamt').addEventListener('click', function () {
            copyText(document.getElementById('damount').textContent.trim(), 'Nominal tersalin. Tempel di kolom jumlah, jangan diubah.');
        });
    }

    function qrCanvas() {
        return document.querySelector('#qrbox canvas');
    }

    document.getElementById('saved').addEventListener('click', function () {
        var canvas = qrCanvas();
        if (!canvas) { return; }
        var a = document.createElement('a');
        a.href = canvas.toDataURL('image/png');
        a.download = 'qris-' + orderId + '.png';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        document.getElementById('statusline').textContent = 'Gambar tersimpan. Buka DANA, pilih Scan QRIS, lalu ambil dari galeri.';
    });

    document.getElementById('opendana').addEventListener('click', function () {
        var opened = false;
        function onHide() { opened = true; }
        document.addEventListener('visibilitychange', onHide);
        openDanaApp();
        setTimeout(function () {
            document.removeEventListener('visibilitychange', onHide);
            if (!opened) {
                document.getElementById('statusline').textContent = 'DANA tidak terbuka. Coba tekan sekali lagi; kalau tetap tidak, tekan Simpan QR lalu pindai dari galeri, atau pakai kartu kirim manual di atas.';
            }
        }, 1800);
    });

    document.getElementById('submit').addEventListener('click', function () {
        var button = this;
        button.disabled = true;
        fetch('/bayar/' + orderId + '/sudah', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'X-CSRF-TOKEN': @json(csrf_token())
            },
            body: JSON.stringify({})
        }).then(function (r) { return r.json(); }).then(function (d) {
            if (!applyState(d.status || 'waiting')) { button.disabled = false; }
        }).catch(function () {
            button.disabled = false;
            document.getElementById('statusline').textContent = 'Gagal mengirim. Coba tekan sekali lagi.';
        });
    });

    setInterval(function () {
        if (status === 'paid' || status === 'rejected') return;
        fetch('/bayar/' + orderId + '/status', { headers: { 'Accept': 'application/json' } })
            .then(function (r) { return r.json(); })
            .then(function (d) { if (d.status) { applyState(d.status); } })
            .catch(function () {});
    }, 5000);
})();
</script>
</body>
</html>
