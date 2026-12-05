<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Pesanan QRIS DANA</title>
    <style>
        * { box-sizing: border-box; }
        body { margin: 0; padding: 20px 14px 40px; font-family: -apple-system, "Segoe UI", Roboto, sans-serif; background: #f6f5fb; color: #1b1035; }
        h1 { font-size: 19px; margin: 0 0 4px; }
        .sub { color: #6b6480; font-size: 13px; margin: 0 0 16px; }
        .flash { padding: 12px 14px; border-radius: 12px; background: #e8f7ee; color: #146c37; font-size: 13px; margin-bottom: 14px; }
        .flash.bad { background: #fdeaea; color: #a11d1d; }
        .totals { display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 16px; }
        .stat { flex: 1 1 40%; background: #fff; border: 1px solid #e6e2f0; border-radius: 14px; padding: 12px; }
        .stat b { display: block; font-size: 18px; }
        .stat span { font-size: 12px; color: #6b6480; }
        table { width: 100%; border-collapse: collapse; background: #fff; border: 1px solid #e6e2f0; border-radius: 14px; overflow: hidden; font-size: 13px; }
        th, td { text-align: left; padding: 10px 8px; border-bottom: 1px solid #f0edf7; vertical-align: top; }
        th { background: #faf9fe; font-size: 12px; color: #6b6480; font-weight: 600; }
        .badge { display: inline-block; padding: 3px 8px; border-radius: 8px; font-size: 11px; font-weight: 700; }
        .pending { background: #f1f0f6; color: #4b4660; }
        .waiting { background: #fff4d6; color: #8a5a00; }
        .paid { background: #e8f7ee; color: #146c37; }
        .rejected { background: #fdeaea; color: #a11d1d; }
        .act { display: flex; gap: 6px; flex-wrap: wrap; }
        .act button { border: 0; border-radius: 9px; padding: 8px 10px; font-size: 12px; font-weight: 700; }
        .ok { background: #146c37; color: #fff; }
        .no { background: #f1f0f6; color: #4b4660; }
        .note { font-size: 11px; color: #6b6480; margin-top: 4px; word-break: break-word; }
        .empty { background: #fff; border: 1px dashed #d8d3e8; border-radius: 14px; padding: 22px; text-align: center; color: #6b6480; font-size: 13px; }
        .warnbox { padding: 12px 14px; border-radius: 12px; background: #fff4d6; color: #8a5a00; font-size: 13px; margin-bottom: 14px; line-height: 1.6; }
    </style>
</head>
<body>
    <h1>Pesanan QRIS DANA</h1>
    <p class="sub">Top up manual ke QRIS DANA Anda. Koin hanya masuk setelah Anda menekan Setujui.</p>

    @if (! $active || ! $hasPayload)
        <div class="warnbox">
            QRIS DANA belum siap: {{ ! $hasPayload ? 'payload QRIS belum disimpan' : 'kanal sedang dimatikan' }}. Buka <a href="/admin/qris-settings">Mesin QRIS</a> untuk melengkapinya, kalau tidak pembeli tidak melihat baris ini.
        </div>
    @endif

    @if (session('dana_flash'))
        <div class="flash">{{ session('dana_flash') }}</div>
    @endif

    <div class="totals">
        <div class="stat"><b>{{ $totals['waiting'] }}</b><span>menunggu persetujuan</span></div>
        <div class="stat"><b>{{ $totals['paid'] }}</b><span>sudah disetujui</span></div>
        <div class="stat"><b>Rp {{ number_format($totals['amount'], 0, ',', '.') }}</b><span>total masuk</span></div>
        <div class="stat"><b>{{ number_format($totals['coins'], 0, ',', '.') }}</b><span>koin terkirim</span></div>
    </div>

    @if ($orders->isEmpty())
        <div class="empty">Belum ada pesanan. Pesanan muncul di sini setelah pembeli menekan "Saya sudah bayar".</div>
    @else
        <table>
            <thead>
                <tr>
                    <th>Pesanan</th>
                    <th>Koin</th>
                    <th>Nominal</th>
                    <th>Status</th>
                    <th>Aksi</th>
                </tr>
            </thead>
            <tbody>
            @foreach ($orders as $order)
                <tr>
                    <td>
                        DANA-{{ $order->coin_log_id }}
                        <div class="note">{{ $order->created_at }} · user {{ $order->user_id }}</div>
                        @if (! empty($order->note))
                            <div class="note">Catatan: {{ $order->note }}</div>
                        @endif
                    </td>
                    <td>{{ number_format((int) $order->coins, 0, ',', '.') }}</td>
                    <td>Rp {{ number_format((float) $order->amount, 0, ',', '.') }}</td>
                    <td><span class="badge {{ $order->status }}">{{ $order->status }}</span></td>
                    <td>
                        @if ($order->status !== 'paid')
                            <div class="act">
                                <form method="POST" action="/admin/dana-orders/{{ $order->coin_log_id }}/approve" onsubmit="return confirm('Setujui pesanan ini dan kirim koinnya? Pastikan mutasi DANA sudah masuk.');">
                                    @csrf
                                    <button class="ok" type="submit">Setujui</button>
                                </form>
                                <form method="POST" action="/admin/dana-orders/{{ $order->coin_log_id }}/reject">
                                    @csrf
                                    <button class="no" type="submit">Tolak</button>
                                </form>
                            </div>
                        @else
                            <span class="note">selesai</span>
                        @endif
                    </td>
                </tr>
            @endforeach
            </tbody>
        </table>
    @endif
</body>
</html>
