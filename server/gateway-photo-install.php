<?php
$root = getenv('APP_ROOT') ?: '/app';

$route = <<<'CODE'
<?php
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Storage;
Route::group(['prefix' => config('admin.route.prefix', 'admin'), 'middleware' => ['web', 'admin', 'adminIp', 'multiLanguage']], function () {
    Route::post('gateway-photo/{id}', function (Request $request, int $id) {
        $request->validate(['photo' => ['required', 'file', 'mimes:png,jpg,jpeg,webp,svg', 'max:4096']]);
        $row = DB::table('payment_coins')->where('id', $id)->first();
        abort_if($row === null, 404);
        $path = $request->file('photo')->store('images/payments', 'public');
        abort_if(! is_string($path) || $path === '', 500, 'Berkas gagal disimpan.');
        $old = (string) $row->photo;
        if ($old !== '' && $old !== $path && str_starts_with($old, 'images/payments/')) {
            Storage::disk('public')->delete($old);
        }
        DB::table('payment_coins')->where('id', $id)->update(['photo' => $path, 'updated_at' => now()]);
        return back()->with('gateway_flash', 'Foto ' . $row->title . ' disimpan.');
    });
});
CODE;

$blade = <<<'CODE'
{!! app('view')->file(base_path('Modules/PaymentGateways/Resources/views/edit/gateway_settings.blade.php'), get_defined_vars())->render() !!}
<x-panel.card title="Foto gateway" :subtitle="__('paymentgateways::admin.' . $row->title)">
    @if (session('gateway_flash'))
        <div style="padding:10px 12px;border-radius:10px;background:#e8f7ee;color:#146c37;font-size:13px;margin-bottom:10px">{{ session('gateway_flash') }}</div>
    @endif
    <div class="pnl-row-c">
        <x-panel.product-image :url="$row->photo ? getImagePath($row->photo) : asset('images/dollar.jpg')" kind="image" size="md" />
    </div>
    <form action="{{ url('admin/gateway-photo/' . $row->id) }}" method="POST" enctype="multipart/form-data" autocomplete="off">
        @csrf
        <input type="file" name="photo" accept="image/png,image/jpeg,image/webp,image/svg+xml" required>
        <x-panel.button type="submit" variant="primary" size="sm" icon="fa fa-upload">Unggah foto</x-panel.button>
    </form>
    <x-panel.alert tone="info">PNG, JPG, WEBP, atau SVG persegi, maksimal 4 MB. Foto ini yang tampil di daftar top-up aplikasi.</x-panel.alert>
</x-panel.card>
CODE;

foreach (["$root/routes/gateway-photo.php" => $route, "$root/resources/views/vendor/payment_gateways/edit/gateway_settings.blade.php" => $blade] as $path => $code) {
    if (! is_dir(dirname($path))) {
        mkdir(dirname($path), 0775, true);
    }
    file_put_contents($path, $code);
    echo "tulis $path\n";
}

$web = "$root/routes/web.php";
$text = (string) file_get_contents($web);
if (! str_contains($text, 'gateway-photo.php')) {
    file_put_contents($web, rtrim($text) . "\nrequire __DIR__ . '/gateway-photo.php';\n");
    echo "tambal routes/web.php\n";
}

require "$root/vendor/autoload.php";
$app = require "$root/bootstrap/app.php";
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();
$kernel->call('route:clear');
$kernel->call('view:clear');
echo "selesai\n";
