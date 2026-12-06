<?php

declare(strict_types=1);

/*
 * Pindahkan semua gift lucky ke satu tab kategorinya sendiri bernama "Lucky Gift".
 *
 * Kategori bertipe `lucky_gift` menolak jalur kirim biasa, jadi tab ini sengaja dibuat bertipe
 * `normal` dengan judul "Lucky Gift": aplikasi menampilkannya sebagai tab sendiri, dan gift di
 * dalamnya tetap bisa dikirim lewat PlaceGiftController. Undian tidak bergantung pada kategori,
 * melainkan pada `lucky_gift_ids`, jadi perpindahan ini tidak mematikan undian.
 *
 * Jalankan sekali di dalam container:
 *   php /app/make-lucky-tab.php
 */

require __DIR__ . '/vendor/autoload.php';

$app = require __DIR__ . '/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

use App\Models\Config;
use Illuminate\Support\Facades\Cache;
use Modules\Gifts\Entities\Gift;
use Modules\Gifts\Entities\GiftCategory;

$category = GiftCategory::where('type', 'normal')->get()->first(static function ($row) {
    return stripos((string) json_encode($row->title), 'lucky') !== false;
});

if ($category === null) {
    $category = GiftCategory::create([
        'title' => ['en' => 'Lucky Gift', 'id' => 'Lucky Gift'],
        'type' => 'normal',
        'sort' => 99,
    ]);
    echo "kategori baru dibuat: {$category->id}" . PHP_EOL;
} else {
    echo "kategori dipakai: {$category->id}" . PHP_EOL;
}

$raw = (string) (Config::where('name', 'lucky_gift_ids')->value('value') ?? '');
$ids = array_values(array_filter(array_map('intval', explode(',', $raw))));

if ($ids === []) {
    $ids = [3];
}

foreach ($ids as $id) {
    $gift = Gift::find($id);

    if ($gift === null) {
        echo "gift {$id} tidak ada" . PHP_EOL;
        continue;
    }

    $gift->gift_category_id = $category->id;
    $gift->enable = 1;
    $gift->save();

    echo "gift {$id} harga {$gift->price} -> kategori {$gift->gift_category_id}, type {$gift->type}" . PHP_EOL;
}

Cache::forget('gift_categories:api');

try {
    Cache::tags('gifts')->flush();
} catch (\Throwable $e) {
    Cache::flush();
}

echo 'tab=' . $category->id . ' judul=' . json_encode($category->title) . ' gift=' . implode(',', $ids) . PHP_EOL;
