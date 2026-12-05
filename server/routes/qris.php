<?php

use App\Http\Controllers\QrisGatewayController;
use App\Payments\QrisDriver;
use Illuminate\Support\Facades\Route;
use Modules\PaymentGateways\Services\GatewayRegistry;

/*
| The QRIS gateway: registered here so the payment gateways feature offers it in the app's
| top up list (the list asks the registry, never a name), and its one public route, which
| Midtrans calls. No auth on that route: the signature inside it is the proof.
*/

if (class_exists(GatewayRegistry::class) && class_exists(QrisDriver::class)) {
    app()->extend(GatewayRegistry::class, fn (GatewayRegistry $registry) => $registry->register(new QrisDriver()));
}

Route::post('/qris/notification', [QrisGatewayController::class, 'notification']);
