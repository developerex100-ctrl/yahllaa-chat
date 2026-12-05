<?php

// One time: make the manual DANA QRIS sellable. Creates the payment_coins row of type dana and
// three packages if they are not there yet. Run it in the app container:
// docker exec appgo-appgo-app-1 php /tmp/seed_dana.php

require '/app/vendor/autoload.php';

$app = require '/app/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

$rate = (float) (DB::table('configs')->where('name', 'midtrans_idr_rate')->value('value') ?? 0);
if ($rate <= 0) {
    $rate = 16000.0;
}

$gateway = DB::table('payment_coins')->where('type', 'dana')->first();

if ($gateway) {
    $gatewayId = (int) $gateway->id;
    DB::table('payment_coins')->where('id', $gatewayId)->update([
        'status' => 1,
        'package_type' => 'user',
        'updated_at' => now(),
    ]);
} else {
    $row = [
        'title' => 'QRIS DANA',
        'photo' => null,
        'type' => 'dana',
        'status' => 1,
        'package_type' => 'user',
        'created_at' => now(),
        'updated_at' => now(),
    ];
    if (Schema::hasColumn('payment_coins', 'description')) {
        $row['description'] = 'Bayar ke QRIS DANA, koin disetujui admin.';
    }
    $gatewayId = (int) DB::table('payment_coins')->insertGetId($row);
}

$packages = [
    [100000, 10000],
    [550000, 50000],
    [1200000, 100000],
];

$sort = 0;
foreach ($packages as [$coins, $idr]) {
    $sort++;
    $usd = round($idr / $rate, 6);

    $exists = DB::table('coins')
        ->where('payment_gateway_id', $gatewayId)
        ->where('coin', $coins)
        ->exists();

    if ($exists) {
        DB::table('coins')
            ->where('payment_gateway_id', $gatewayId)
            ->where('coin', $coins)
            ->update(['usd' => $usd, 'status' => 1, 'updated_at' => now()]);
        continue;
    }

    $row = [
        'payment_gateway_id' => $gatewayId,
        'usd' => $usd,
        'coin' => $coins,
        'status' => 1,
        'sort' => $sort,
        'created_at' => now(),
        'updated_at' => now(),
    ];
    $have = Schema::getColumnListing('coins');
    $row = array_intersect_key($row, array_flip($have));

    DB::table('coins')->insert($row);
}

$open = DB::table('coins')->where('payment_gateway_id', $gatewayId)->count();

echo "payment_coins id {$gatewayId} type dana, {$open} packages, rate {$rate}\n";
