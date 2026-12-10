<?php

declare(strict_types=1);

namespace Modules\VipCenter\Providers;

use Illuminate\Foundation\Support\Providers\RouteServiceProvider as ServiceProvider;
use Illuminate\Support\Facades\Route;

/** The app’s VIP routes are stateless and live under /api, the panel's under the admin prefix (Routes/web.php). */
class RouteServiceProvider extends ServiceProvider
{
    protected $moduleNamespace = 'Modules\VipCenter\Http\Controllers';

    public function map(): void
    {
        Route::prefix('api')
            ->middleware('api')
            ->namespace($this->moduleNamespace)
            ->group(module_path('VipCenter', '/Routes/api.php'));

        Route::middleware('web')
            ->namespace($this->moduleNamespace)
            ->group(module_path('VipCenter', '/Routes/web.php'));
    }
}
