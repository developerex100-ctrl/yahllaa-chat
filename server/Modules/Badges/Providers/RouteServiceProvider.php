<?php

declare(strict_types=1);

namespace Modules\Badges\Providers;

use Illuminate\Foundation\Support\Providers\RouteServiceProvider as ServiceProvider;
use Illuminate\Support\Facades\Route;

/** The app's badge routes are stateless and live under /api, the panel's under the admin prefix (Routes/web.php). */
class RouteServiceProvider extends ServiceProvider
{
    protected $moduleNamespace = 'Modules\Badges\Http\Controllers';

    public function map(): void
    {
        Route::prefix('api')
            ->middleware('api')
            ->namespace($this->moduleNamespace)
            ->group(module_path('Badges', '/Routes/api.php'));

        Route::middleware('web')
            ->namespace($this->moduleNamespace)
            ->group(module_path('Badges', '/Routes/web.php'));
    }
}
