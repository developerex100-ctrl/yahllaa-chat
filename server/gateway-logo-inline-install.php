<?php

/*
 * Pemasang unggah foto gateway DI DALAM halaman edit QRIS DANA.
 *
 * Modul PaymentGateways bertanda tangan, jadi berkasnya tidak disentuh. Yang dipakai jalur
 * timpa view bawaan Laravel: resources/views/vendor/<namespace>/... dibaca sebelum view modul,
 * jadi kartu "Foto gateway" muncul di halaman edit yang sama tanpa mengubah satu baris pun
 * di dalam modul. Unggahannya ditangani controller kecil di app/ yang sudah dipasang
 * sebelumnya (GatewayLogoAdminController), yang hanya menulis kolom photo baris payment_coins.
 *
 * Aman dijalankan dua kali.
 * Pakai: docker cp gateway-logo-inline-install.php <container>:/app/ && docker exec <container> php /app/gateway-logo-inline-install.php
 */

$root = getenv('APP_ROOT') ?: '/app';

function gateway_inline_put(string $path, string $code): void
{
    $dir = dirname($path);
    if (! is_dir($dir)) {
        mkdir($dir, 0775, true);
    }
    file_put_contents($path, $code);
    echo "tulis $path\n";
}

// 1. Controller: setelah unggah, kembali ke halaman edit yang sedang dibuka, bukan ke halaman lain.
gateway_inline_put("$root/app/Http/Controllers/GatewayLogoAdminController.php", <<<'CODE'
<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/**
 * Foto/logo tiap gateway pembayaran. Yang disimpan hanya kolom photo pada baris payment_coins,
 * kolom yang sama yang dibaca aplikasi saat menampilkan daftar top-up, jadi tidak ada salinan
 * kedua di mana pun. Halaman editnya milik modul; unggahannya ditangani di sini.
 */
final class GatewayLogoAdminController extends Controller
{
    /** Folder unggahan: sama dengan tempat logo bawaan add-on, supaya satu jalur untuk semua. */
    private const FOLDER = 'images/payments';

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

        return $this->back($request, 'Foto ' . $row->title . ' disimpan.');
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

        return $this->back($request, 'Foto ' . $row->title . ' dihapus.');
    }

    /** The page the upload came from (the gateway's edit page), never a fixed destination. */
    private function back(Request $request, string $message): RedirectResponse
    {
        $referer = (string) $request->headers->get('referer');

        return redirect()->to($referer !== '' ? $referer : url('admin/payment-coins'))
            ->with('gateway_flash', $message);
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

// 2. Rute unggah: hanya POST, tanpa halaman daftar terpisah.
gateway_inline_put("$root/routes/gateway-logo-web.php", <<<'CODE'
<?php

use App\Http\Controllers\GatewayLogoAdminController;
use Illuminate\Support\Facades\Route;

/*
| Unggah foto gateway, dipakai kartu "Foto gateway" di halaman edit barisnya.
*/
Route::group([
    'prefix' => config('admin.route.prefix', 'admin'),
    'middleware' => ['web', 'admin', 'adminIp', 'multiLanguage'],
], function () {
    Route::post('gateway-logos/{id}/photo', [GatewayLogoAdminController::class, 'upload']);
    Route::post('gateway-logos/{id}/clear', [GatewayLogoAdminController::class, 'clear']);
});

CODE);

// 3. Timpa view kartu gateway: salinan view modul + kartu Foto gateway di bawahnya.
gateway_inline_put("$root/resources/views/vendor/payment_gateways/edit/gateway_settings.blade.php", <<<'BLADE'
{{-- The settings of one gateway, on the edit page of its row in the recharge centre (kit): the switch, the fields the gateway's add-on draws
     through the 'payment_gateways.edit_form' slot (its secret keys, its mode, its rate, its links) and one save. It posts to the settings route
     (admin.app.settings.update), so every guard of that route holds: a blank secret box keeps the stored key, a gateway is opened only when its
     keys, its settings and one open coin package are complete. The page names no gateway: the add-on's own view draws its fields. --}}
@php
    $type = (string) $row->type;
    $field = 'is_' . $type . '_active';
    $refused = $errors->first($field);
    $packagesMissing = $missing['packages'];
@endphp
<form action="{{ route('admin.app.settings.update') }}" method="POST" id="gatewayEditForm" autocomplete="off">
    @csrf
    <input type="hidden" name="payment_getaway_id" value="{{ $row->id }}">
    <x-panel.card :title="__('paymentgateways::admin.gateway_settings')" :subtitle="__('paymentgateways::admin.' . $row->title)">
        <div class="pnl-row-c">
            <x-panel.product-image :url="$row->photo ? getImagePath($row->photo) : asset('images/dollar.jpg')" kind="image" size="md" />
        </div>
        <input type="hidden" name="{{ $field }}" value="0">
        <x-panel.switch-item :id="$type . 'Radio'" :label="__('paymentgateways::admin.gateway_switch')" :name="$field" :checked="(int) $row->status === 1" />

        @if ($refused !== '')
            <x-panel.alert tone="danger">
                {{ $refused }}
                @if ($packagesMissing)
                    <x-panel.button href="{{ \Modules\PaymentGateways\Support\GatewayActivation::addPackageUrl($row) }}" variant="primary" size="sm" icon="fas fa-plus">{{ __('paymentgateways::admin.add_package') }}</x-panel.button>
                @endif
            </x-panel.alert>
        @elseif ((int) $row->status !== 1 && ($missing['secrets'] !== [] || $missing['settings'] !== [] || $packagesMissing))
            <x-panel.alert tone="warning">
                {{ __('paymentgateways::admin.closed_missing') }}
                <ul>
                    @if ($missing['secrets'] !== [])<li>{{ __('paymentgateways::admin.missing_secrets') }}</li>@endif
                    @if ($missing['settings'] !== [])<li>{{ __('paymentgateways::admin.missing_settings') }}</li>@endif
                    @if ($packagesMissing)<li>{{ __('paymentgateways::admin.missing_packages') }}</li>@endif
                </ul>
                @if ($packagesMissing)
                    <x-panel.button href="{{ \Modules\PaymentGateways\Support\GatewayActivation::addPackageUrl($row) }}" variant="primary" size="sm" icon="fas fa-plus">{{ __('paymentgateways::admin.add_package') }}</x-panel.button>
                @endif
            </x-panel.alert>
        @endif

        <div class="pnl-fgrid">
            @if ($formView !== null)
                @include($formView, ['settings' => $settings, 'row' => $row])
            @endif
            <x-panel.alert tone="info" class="span-2">{{ __('paymentgateways::admin.gateway_switch_hint') }}</x-panel.alert>
        </div>

    </x-panel.card>
    <x-panel.save-bar attached :more="false" />
</form>

{{-- Foto gateway: unggahan pemilik, di halaman edit yang sama supaya tidak ada layar kedua.
     Formulir terpisah karena formulir pengaturan di atas sudah memakai satu form. --}}
<x-panel.card :title="'Foto gateway'" :subtitle="__('paymentgateways::admin.' . $row->title)">
    <form action="{{ url('admin/gateway-logos/' . $row->id . '/photo') }}" method="POST" enctype="multipart/form-data" autocomplete="off">
        @csrf
        <div class="pnl-row-c">
            <x-panel.product-image :url="$row->photo ? getImagePath($row->photo) : asset('images/dollar.jpg')" kind="image" size="md" />
        </div>
        <input type="file" name="photo" accept="image/png,image/jpeg,image/webp,image/svg+xml" required>
        <x-panel.button type="submit" variant="primary" size="sm" icon="fa fa-upload">Unggah foto</x-panel.button>
    </form>
    <x-panel.alert tone="info">PNG, JPG, WEBP, atau SVG persegi, maksimal 4 MB. Foto ini yang tampil di daftar top-up aplikasi; tutup dan buka lagi aplikasinya setelah mengganti.</x-panel.alert>
</x-panel.card>

BLADE);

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

// 4. Halaman daftar terpisah dibuang: cukup satu tempat, di halaman edit.
try {
    if (\Illuminate\Support\Facades\Schema::hasTable('admin_menu')) {
        $menuId = \Illuminate\Support\Facades\DB::table('admin_menu')->where('uri', 'gateway-logos')->value('id');
        if ($menuId) {
            if (\Illuminate\Support\Facades\Schema::hasTable('admin_role_menu')) {
                \Illuminate\Support\Facades\DB::table('admin_role_menu')->where('menu_id', $menuId)->delete();
            }
            \Illuminate\Support\Facades\DB::table('admin_menu')->where('id', $menuId)->delete();
            echo "menu Gateway Logos dicabut\n";
        } else {
            echo "tidak ada menu Gateway Logos, aman\n";
        }
    }
} catch (\Throwable $e) {
    echo 'menu dilewati: ' . $e->getMessage() . "\n";
}

$kernel->call('route:clear');
$kernel->call('view:clear');
echo "selesai. buka Recharge Center > Edit QRIS DANA, kartu Foto gateway ada di bawah tombol Simpan.\n";
