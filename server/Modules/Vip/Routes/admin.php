<?php

use Illuminate\Support\Facades\Route;
use Modules\Vip\Admin\VipDedicateController;
use Modules\Vip\Admin\VipLevelController;
use Modules\Vip\Admin\VipPrivilegeController;
use Modules\Vip\Admin\VipSettingController;
use Modules\Vip\Admin\VipWareController;

Route::group(
    [
        'prefix' => config('admin.route.prefix'),
        'middleware' => ['web', 'admin', 'admin.access', 'adminIp', 'multiLanguage', 'admin.rbac'],
        'as' => config('admin.route.prefix') . '.',
    ],
    function (): void {
        Route::resource('vip-levels', VipLevelController::class);
        Route::resource('vip-wares', VipWareController::class);
        Route::resource('vip-privileges', VipPrivilegeController::class);
        Route::resource('vip-settings', VipSettingController::class);
        Route::resource('vip-dedicate', VipDedicateController::class);
    }
);
