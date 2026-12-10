<?php

declare(strict_types=1);

use Illuminate\Support\Facades\Route;
use Modules\VipCenter\Http\Controllers\Admin\VipDedicateController;
use Modules\VipCenter\Http\Controllers\Admin\VipLevelController;

Route::group(
    [
        'prefix' => config('admin.route.prefix'),
        'middleware' => ['web', 'admin', 'admin.access', 'adminIp', 'multiLanguage', 'admin.rbac'],
        'as' => config('admin.route.prefix') . '.',
    ],
    function (): void {
        Route::resource('vip-levels', VipLevelController::class);
        Route::resource('vip-dedicate', VipDedicateController::class);
    }
);
