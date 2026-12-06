<?php

/*
 * Pemasang halaman panel Lucky Gift. Menulis controller, rute, dan view, lalu menambahkan
 * require ke routes/web.php bila belum ada. Aman dijalankan dua kali.
 */

$root = getenv('APP_ROOT') ?: '/app';

function lucky_panel_put(string $path, string $code): void
{
    $dir = dirname($path);
    if (! is_dir($dir)) {
        mkdir($dir, 0775, true);
    }
    file_put_contents($path, $code);
    echo "tulis $path\n";
}

lucky_panel_put("$root/app/Http/Controllers/LuckyGiftAdminController.php", <<<'CODE'
<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Lucky\LuckyGift;
use App\Models\Config;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\View\View;
use Modules\Gifts\Entities\Gift;

/**
 * The lucky gift's one panel page: the pool, the shares, which gifts are lucky, and the rounds that
 * were played. Everything it writes is what the draw itself reads, so there is no second copy of a
 * setting anywhere.
 */
final class LuckyGiftAdminController extends Controller
{
    public function index(): View
    {
        $pool = DB::table('lucky_gift_pool')->where('id', 1)->first();

        return view('lucky.index', [
            'pool' => $pool,
            'rounds' => DB::table('lucky_gift_rounds')->orderByDesc('id')->limit(50)->get(),
            'gifts' => Gift::query()->get(['id', 'name', 'price']),
            'ids' => LuckyGift::giftIds(),
            'totals' => [
                'count' => (int) DB::table('lucky_gift_rounds')->count(),
                'bet' => (int) DB::table('lucky_gift_rounds')->sum('bet_total'),
                'win' => (int) DB::table('lucky_gift_rounds')->sum('win_total'),
                'app' => (int) DB::table('lucky_gift_rounds')->sum('app_cut'),
                'host' => (int) DB::table('lucky_gift_rounds')->sum('host_cut'),
            ],
        ]);
    }

    public function save(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'gift_ids' => ['nullable', 'string', 'max:200'],
            'app_share_bps' => ['required', 'integer', 'min:0', 'max:5000'],
            'host_share_bps' => ['required', 'integer', 'min:0', 'max:5000'],
            'daily_win_cap' => ['required', 'integer', 'min:0'],
            'winning_sound_threshold' => ['required', 'integer', 'min:0'],
        ]);

        $ids = [];
        foreach (explode(',', (string) ($data['gift_ids'] ?? '')) as $piece) {
            $id = (int) trim($piece);
            if ($id > 0) {
                $ids[] = $id;
            }
        }

        Config::updateOrCreate(['name' => 'lucky_gift_ids'], ['value' => implode(',', $ids)]);
        DB::table('lucky_gift_pool')->where('id', 1)->update([
            'app_share_bps' => (int) $data['app_share_bps'],
            'host_share_bps' => (int) $data['host_share_bps'],
            'daily_win_cap' => (int) $data['daily_win_cap'],
            'winning_sound_threshold' => (int) $data['winning_sound_threshold'],
            'updated_at' => now(),
        ]);

        return redirect('/admin/lucky-gifts')->with('lucky_flash', 'Pengaturan lucky gift disimpan.');
    }

    /** Sets the pool balance outright, for the owner who wants to seed a jackpot before launch. */
    public function pool(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'balance' => ['required', 'integer', 'min:0'],
        ]);

        DB::table('lucky_gift_pool')->where('id', 1)->update([
            'balance' => (int) $data['balance'],
            'updated_at' => now(),
        ]);

        return redirect('/admin/lucky-gifts')->with('lucky_flash', 'Saldo kolam diset.');
    }
}

CODE);

lucky_panel_put("$root/routes/lucky-web.php", <<<'CODE'
<?php

use App\Http\Controllers\LuckyGiftAdminController;
use Illuminate\Support\Facades\Route;

/*
| The lucky gift's panel page, behind the same admin guard as the DANA orders page.
*/
Route::group([
    'prefix' => config('admin.route.prefix', 'admin'),
    'middleware' => ['web', 'admin', 'adminIp', 'multiLanguage'],
], function () {
    Route::get('lucky-gifts', [LuckyGiftAdminController::class, 'index']);
    Route::post('lucky-gifts/save', [LuckyGiftAdminController::class, 'save']);
    Route::post('lucky-gifts/pool', [LuckyGiftAdminController::class, 'pool']);
});

CODE);

lucky_panel_put("$root/resources/views/lucky/index.blade.php", <<<'CODE'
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

CODE);

$web = "$root/routes/web.php";
$text = (string) file_get_contents($web);
if (! str_contains($text, 'lucky-web.php')) {
    $needle = "require __DIR__ . '/qris-web.php';";
    if (str_contains($text, $needle)) {
        $text = str_replace($needle, $needle . "\nrequire __DIR__ . '/lucky-web.php';", $text);
    } else {
        $text .= "\nrequire __DIR__ . '/lucky-web.php';\n";
    }
    file_put_contents($web, $text);
    echo "tambal routes/web.php\n";
} else {
    echo "routes/web.php sudah memuat lucky-web\n";
}

require "$root/vendor/autoload.php";
$app = require "$root/bootstrap/app.php";
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();
$kernel->call('route:clear');
$kernel->call('view:clear');
echo "selesai. buka /admin/lucky-gifts\n";
