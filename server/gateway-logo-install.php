<?php

/*
 * Pemasang halaman panel "Gateway Logos": unggah foto/logo tiap gateway (baris payment_coins)
 * langsung dari panel. Modul PaymentGateways bertanda tangan, jadi halamannya berdiri sendiri
 * di app/ dan tidak menyentuh modul. Aman dijalankan dua kali.
 *
 * Pakai: docker cp gateway-logo-install.php <container>:/app/ && docker exec <container> php /app/gateway-logo-install.php
 */

$root = getenv('APP_ROOT') ?: '/app';

function gateway_logo_put(string $path, string $code): void
{
    $dir = dirname($path);
    if (! is_dir($dir)) {
        mkdir($dir, 0775, true);
    }
    file_put_contents($path, $code);
    echo "tulis $path\n";
}

gateway_logo_put("$root/app/Http/Controllers/GatewayLogoAdminController.php", <<<'CODE'
<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\View\View;

/**
 * Foto/logo tiap gateway pembayaran. Yang disimpan hanya kolom photo pada baris payment_coins,
 * kolom yang sama yang dibaca aplikasi saat menampilkan daftar top-up, jadi tidak ada salinan
 * kedua di mana pun.
 */
final class GatewayLogoAdminController extends Controller
{
    /** Folder unggahan: sama dengan tempat logo bawaan add-on, supaya satu jalur untuk semua. */
    private const FOLDER = 'images/payments';

    public function index(): View
    {
        return view('admin.gateway-logo', [
            'rows' => DB::table('payment_coins')->orderBy('id')->get(['id', 'title', 'type', 'photo', 'status']),
        ]);
    }

    public function upload(Request $request, int $id): RedirectResponse
    {
        $request->validate([
            'photo' => ['required', 'file', 'mimes:png,jpg,jpeg,webp,svg', 'max:4096'],
        ]);

        $row = DB::table('payment_coins')->where('id', $id)->first();
        abort_if($row === null, 404);

        $path = $request->file('photo')->store(self::FOLDER, 'public');
        abort_if(! is_string($path) || $path === '', 500, 'Berkas gagal disimpan.');

        $this->forgetOld((string) $row->photo, $path);

        DB::table('payment_coins')->where('id', $id)->update([
            'photo' => $path,
            'updated_at' => now(),
        ]);

        return redirect('/admin/gateway-logos')->with('gateway_flash', 'Foto ' . $row->title . ' disimpan.');
    }

    public function clear(Request $request, int $id): RedirectResponse
    {
        $row = DB::table('payment_coins')->where('id', $id)->first();
        abort_if($row === null, 404);

        $this->forgetOld((string) $row->photo, '');

        DB::table('payment_coins')->where('id', $id)->update([
            'photo' => null,
            'updated_at' => now(),
        ]);

        return redirect('/admin/gateway-logos')->with('gateway_flash', 'Foto ' . $row->title . ' dihapus.');
    }

    /**
     * Only a file this page put there is deleted: a logo the add-on shipped, or a picture an admin
     * uploaded somewhere else, is left alone.
     */
    private function forgetOld(string $old, string $keep): void
    {
        if ($old === '' || $old === $keep || ! str_starts_with($old, self::FOLDER . '/')) {
            return;
        }

        Storage::disk('public')->delete($old);
    }
}

CODE);

gateway_logo_put("$root/routes/gateway-logo-web.php", <<<'CODE'
<?php

use App\Http\Controllers\GatewayLogoAdminController;
use Illuminate\Support\Facades\Route;

/*
| Foto/logo gateway: halaman panel di balik penjaga admin yang sama dengan halaman Lucky Gift.
*/
Route::group([
    'prefix' => config('admin.route.prefix', 'admin'),
    'middleware' => ['web', 'admin', 'adminIp', 'multiLanguage'],
], function () {
    Route::get('gateway-logos', [GatewayLogoAdminController::class, 'index']);
    Route::post('gateway-logos/{id}/photo', [GatewayLogoAdminController::class, 'upload']);
    Route::post('gateway-logos/{id}/clear', [GatewayLogoAdminController::class, 'clear']);
});

CODE);

gateway_logo_put("$root/resources/views/admin/gateway-logo.blade.php", <<<'CODE'
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Gateway Logos</title>
    <style>
        * { box-sizing: border-box; }
        body { margin: 0; padding: 20px 14px 40px; font-family: -apple-system, "Segoe UI", Roboto, sans-serif; background: #f6f5fb; color: #1b1035; }
        h1 { font-size: 19px; margin: 0 0 4px; }
        .sub { color: #6b6480; font-size: 13px; margin: 0 0 16px; line-height: 1.6; }
        .flash { padding: 12px 14px; border-radius: 12px; background: #e8f7ee; color: #146c37; font-size: 13px; margin-bottom: 14px; }
        .row { background: #fff; border: 1px solid #e6e2f0; border-radius: 14px; padding: 14px; margin-bottom: 12px; }
        .head { display: flex; align-items: center; gap: 12px; }
        .pic { width: 56px; height: 56px; border-radius: 14px; background: #f1eff8; border: 1px solid #e6e2f0; display: flex; align-items: center; justify-content: center; overflow: hidden; flex: 0 0 auto; }
        .pic img { width: 100%; height: 100%; object-fit: contain; }
        .pic span { font-size: 11px; color: #9a93b0; }
        .name { font-size: 15px; font-weight: 700; }
        .meta { font-size: 12px; color: #6b6480; margin-top: 3px; }
        form { margin-top: 12px; }
        label { display: block; font-size: 12px; color: #6b6480; margin-bottom: 6px; font-weight: 600; }
        input[type=file] { width: 100%; font-size: 13px; padding: 9px; border: 1px dashed #cfc8e3; border-radius: 10px; background: #faf9fe; }
        button { margin-top: 10px; border: 0; border-radius: 10px; padding: 11px 14px; font-size: 13px; font-weight: 700; color: #fff; background: #118eea; }
        button.danger { background: #fff; color: #b3261e; border: 1px solid #f0c9c5; }
        .hint { font-size: 11px; color: #6b6480; margin-top: 8px; line-height: 1.5; }
    </style>
</head>
<body>
    <h1>Gateway Logos</h1>
    <p class="sub">Foto ini yang tampil di daftar top-up aplikasi. Unggah PNG atau SVG persegi, maksimal 4 MB. Perubahan langsung terbaca aplikasi setelah ditutup dan dibuka lagi.</p>

    @if (session('gateway_flash'))
        <div class="flash">{{ session('gateway_flash') }}</div>
    @endif

    @foreach ($rows as $row)
        @php($photo = (string) $row->photo)
        <div class="row">
            <div class="head">
                <div class="pic">
                    @if ($photo !== '')
                        <img src="{{ str_starts_with($photo, 'http') ? $photo : asset('storage/' . $photo) }}" alt="{{ $row->title }}">
                    @else
                        <span>kosong</span>
                    @endif
                </div>
                <div>
                    <div class="name">{{ $row->title }}</div>
                    <div class="meta">ID {{ $row->id }} &middot; {{ $row->type }} &middot; {{ $row->status ? 'buka' : 'tutup' }}</div>
                </div>
            </div>

            <form method="POST" action="/admin/gateway-logos/{{ $row->id }}/photo" enctype="multipart/form-data">
                @csrf
                <label>Ganti foto {{ $row->title }}</label>
                <input type="file" name="photo" accept="image/png,image/jpeg,image/webp,image/svg+xml" required>
                <button type="submit">Unggah</button>
            </form>

            @if ($photo !== '')
                <form method="POST" action="/admin/gateway-logos/{{ $row->id }}/clear">
                    @csrf
                    <button type="submit" class="danger">Hapus foto</button>
                </form>
            @endif

            <div class="hint">Tersimpan sebagai: {{ $photo !== '' ? $photo : 'belum ada' }}</div>
        </div>
    @endforeach
</body>
</html>

CODE);

$web = "$root/routes/web.php";
$text = (string) file_get_contents($web);
if (! str_contains($text, 'gateway-logo-web.php')) {
    $needle = "require __DIR__ . '/lucky-web.php';";
    if (str_contains($text, $needle)) {
        $text = str_replace($needle, $needle . "\nrequire __DIR__ . '/gateway-logo-web.php';", $text);
    } else {
        $text .= "\nrequire __DIR__ . '/gateway-logo-web.php';\n";
    }
    file_put_contents($web, $text);
    echo "tambal routes/web.php\n";
} else {
    echo "routes/web.php sudah memuat gateway-logo-web\n";
}

require "$root/vendor/autoload.php";
$app = require "$root/bootstrap/app.php";
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

// Menu sidebar: satu baris, diberikan ke semua role. Idempoten.
try {
    if (\Illuminate\Support\Facades\Schema::hasTable('admin_menu')) {
        $exists = \Illuminate\Support\Facades\DB::table('admin_menu')->where('uri', 'gateway-logos')->exists();
        if (! $exists) {
            \Illuminate\Support\Facades\DB::table('admin_menu')->insert([
                'parent_id' => 0,
                'order' => 97,
                'title' => 'Gateway Logos',
                'icon' => 'fa-image',
                'uri' => 'gateway-logos',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            echo "menu Gateway Logos ditambahkan\n";
        }
        $menuId = \Illuminate\Support\Facades\DB::table('admin_menu')->where('uri', 'gateway-logos')->value('id');
        if ($menuId && \Illuminate\Support\Facades\Schema::hasTable('admin_role_menu') && \Illuminate\Support\Facades\Schema::hasTable('admin_roles')) {
            foreach (\Illuminate\Support\Facades\DB::table('admin_roles')->pluck('id') as $roleId) {
                $has = \Illuminate\Support\Facades\DB::table('admin_role_menu')
                    ->where('role_id', $roleId)->where('menu_id', $menuId)->exists();
                if (! $has) {
                    \Illuminate\Support\Facades\DB::table('admin_role_menu')->insert(['role_id' => $roleId, 'menu_id' => $menuId]);
                }
            }
            echo "menu diberikan ke semua role\n";
        }
    }
} catch (\Throwable $e) {
    echo 'menu dilewati: ' . $e->getMessage() . "\n";
}

$kernel->call('route:clear');
$kernel->call('view:clear');
echo "selesai. buka /admin/gateway-logos\n";
