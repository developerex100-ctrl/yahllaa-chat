<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Lucky Gift</title>
    <style>
        * { box-sizing: border-box; }
        body { margin: 0; padding: 20px 14px 40px; font-family: -apple-system, "Segoe UI", Roboto, sans-serif; background: #f6f5fb; color: #1b1035; }
        h1 { font-size: 19px; margin: 0 0 4px; }
        h2 { font-size: 15px; margin: 22px 0 8px; }
        .sub { color: #6b6480; font-size: 13px; margin: 0 0 16px; line-height: 1.6; }
        .flash { padding: 12px 14px; border-radius: 12px; background: #e8f7ee; color: #146c37; font-size: 13px; margin-bottom: 14px; }
        .totals { display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 16px; }
        .stat { flex: 1 1 40%; background: #fff; border: 1px solid #e6e2f0; border-radius: 14px; padding: 12px; }
        .stat b { display: block; font-size: 18px; }
        .stat span { font-size: 12px; color: #6b6480; }
        form { background: #fff; border: 1px solid #e6e2f0; border-radius: 14px; padding: 14px; margin-bottom: 16px; }
        label { display: block; font-size: 12px; color: #6b6480; margin: 10px 0 4px; font-weight: 600; }
        input[type=text], input[type=number] { width: 100%; padding: 10px 12px; border: 1px solid #ded9ec; border-radius: 10px; font-size: 14px; }
        button { margin-top: 12px; border: 0; border-radius: 10px; padding: 11px 14px; font-size: 13px; font-weight: 700; background: #6a1b9a; color: #fff; }
        table { width: 100%; border-collapse: collapse; background: #fff; border: 1px solid #e6e2f0; border-radius: 14px; overflow: hidden; font-size: 12px; }
        th, td { text-align: left; padding: 9px 7px; border-bottom: 1px solid #f0edf7; }
        th { background: #faf9fe; color: #6b6480; font-size: 11px; }
        .win { color: #146c37; font-weight: 700; }
        .empty { background: #fff; border: 1px dashed #d8d3e8; border-radius: 14px; padding: 22px; text-align: center; color: #6b6480; font-size: 13px; }
        .hint { font-size: 11px; color: #6b6480; margin-top: 6px; line-height: 1.5; }
    </style>
</head>
<body>
    <h1>Lucky Gift</h1>
    <p class="sub">Undiannya jalan di server saat gift terkirim. Hadiah dibayar dari kolam di bawah, dan bagian aplikasi serta host diambil dari harga gift.</p>

    @if (session('lucky_flash'))
        <div class="flash">{{ session('lucky_flash') }}</div>
    @endif

    <div class="totals">
        <div class="stat"><b>{{ number_format((int) ($pool->balance ?? 0), 0, ',', '.') }}</b><span>Saldo kolam</span></div>
        <div class="stat"><b>{{ number_format($totals['count'], 0, ',', '.') }}</b><span>Putaran</span></div>
        <div class="stat"><b>{{ number_format($totals['bet'], 0, ',', '.') }}</b><span>Total taruhan</span></div>
        <div class="stat"><b>{{ number_format($totals['win'], 0, ',', '.') }}</b><span>Total menang</span></div>
        <div class="stat"><b>{{ number_format($totals['app'], 0, ',', '.') }}</b><span>Bagian aplikasi</span></div>
        <div class="stat"><b>{{ number_format($totals['host'], 0, ',', '.') }}</b><span>Bagian host</span></div>
    </div>

    <h2>Pengaturan</h2>
    <form method="POST" action="/admin/lucky-gifts/save">
        @csrf
        <label>Gift yang dianggap lucky (id, pisahkan dengan koma)</label>
        <input type="text" name="gift_ids" value="{{ implode(',', $ids) }}" placeholder="3">
        <div class="hint">
            Daftar gift Anda:
            @foreach ($gifts as $gift)
                {{ $gift->id }} = {{ $gift->name }} ({{ number_format((int) $gift->price, 0, ',', '.') }})@if (! $loop->last), @endif
            @endforeach
        </div>

        <label>Bagian aplikasi (basis poin, 100 = 1%)</label>
        <input type="number" name="app_share_bps" value="{{ (int) ($pool->app_share_bps ?? 100) }}" min="0" max="5000">

        <label>Bagian host (basis poin, 1000 = 10%)</label>
        <input type="number" name="host_share_bps" value="{{ (int) ($pool->host_share_bps ?? 1000) }}" min="0" max="5000">

        <label>Batas menang per pengguna per hari (0 = tanpa batas)</label>
        <input type="number" name="daily_win_cap" value="{{ (int) ($pool->daily_win_cap ?? 0) }}" min="0">

        <label>Ambang suara menang (koin)</label>
        <input type="number" name="winning_sound_threshold" value="{{ (int) ($pool->winning_sound_threshold ?? 500) }}" min="0">

        <label>Tabel undian (pengali:bobot, bobot dari 10.000, sisanya zonk)</label>
        <input type="text" name="odds" value="{{ $odds ?? '' }}" maxlength="200">
        <small>Contoh 50:50,5:300,2:1000,1:2500 berarti x50 0,5%, x5 3%, x2 10%, x1 25%, zonk 61,5%.</small>

        <button type="submit">Simpan pengaturan</button>
    </form>

    <h2>Saldo kolam</h2>
    <form method="POST" action="/admin/lucky-gifts/pool">
        @csrf
        <label>Setel saldo kolam</label>
        <input type="number" name="balance" value="{{ (int) ($pool->balance ?? 0) }}" min="0">
        <div class="hint">Hadiah hanya dibayar kalau kolamnya cukup, jadi isi dulu sebelum ada yang menang besar.</div>
        <button type="submit">Simpan saldo</button>
    </form>

    <h2>50 putaran terakhir</h2>
    @if ($rounds->isEmpty())
        <div class="empty">Belum ada putaran. Kirim gift lucky di room untuk memulai.</div>
    @else
        <table>
            <tr><th>Waktu</th><th>User</th><th>Gift</th><th>Taruhan</th><th>Menang</th><th>App</th><th>Host</th></tr>
            @foreach ($rounds as $round)
                <tr>
                    <td>{{ $round->created_at }}</td>
                    <td>{{ $round->user_id }}</td>
                    <td>{{ $round->gift_id }}</td>
                    <td>{{ number_format((int) $round->bet_total, 0, ',', '.') }}</td>
                    <td class="{{ $round->win_total > 0 ? 'win' : '' }}">{{ number_format((int) $round->win_total, 0, ',', '.') }}</td>
                    <td>{{ number_format((int) $round->app_cut, 0, ',', '.') }}</td>
                    <td>{{ number_format((int) $round->host_cut, 0, ',', '.') }}</td>
                </tr>
            @endforeach
        </table>
    @endif
</body>
</html>
