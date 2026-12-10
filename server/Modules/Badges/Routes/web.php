<?php

declare(strict_types=1);

use Illuminate\Support\Facades\Route;
use Modules\Badges\Http\Controllers\Admin\BadgeController;
use Modules\Badges\Http\Controllers\Admin\BadgeUserController;

Route::group(
    [
        'prefix' => config('admin.route.prefix'),
        'middleware' => ['web', 'admin', 'admin.access', 'adminIp', 'multiLanguage', 'admin.rbac'],
        'as' => config('admin.route.prefix') . '.',
    ],
    function (): void {
        Route::resource('badges', BadgeController::class);
        Route::resource('badge-users', BadgeUserController::class);
    }
);
