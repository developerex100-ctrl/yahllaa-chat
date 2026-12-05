<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Payments\DanaCharge;
use App\Payments\DanaDriver;
use Illuminate\Contracts\View\View;
use Illuminate\Http\RedirectResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Modules\PaymentGateways\Traits\PaymentTrait;

/**
 * The admin's side of the manual DANA QRIS: the orders the buyers say they paid, and the two
 * decisions. Approve credits the coins through the gateway claim; reject credits nothing and
 * leaves a note, so a wrong order is refused instead of silently forgotten.
 */
final class DanaAdminController extends Controller
{
    use PaymentTrait;

    public function index(): View
    {
        DanaCharge::ensureTable();

        $orders = DB::table('dana_charges')->orderByDesc('id')->limit(200)->get();

        $totals = [
            'waiting' => DB::table('dana_charges')->where('status', 'waiting')->count(),
            'paid' => DB::table('dana_charges')->where('status', 'paid')->count(),
            'coins' => (int) DB::table('dana_charges')->where('status', 'paid')->sum('coins'),
            'amount' => (float) DB::table('dana_charges')->where('status', 'paid')->sum('amount'),
        ];

        return view('qris.dana-orders', [
            'orders' => $orders,
            'totals' => $totals,
            'active' => DanaDriver::active(),
            'hasPayload' => DanaDriver::payload() !== '',
        ]);
    }

    public function approve(int $id): RedirectResponse
    {
        $charge = DanaCharge::find($id);

        if ($charge === null) {
            abort(404);
        }

        if ($charge->status === 'paid') {
            return redirect('/admin/dana-orders')->with('dana_flash', 'Pesanan ' . $id . ' sudah pernah disetujui.');
        }

        try {
            $this->webhookPayment($id, DanaDriver::TYPE);
        } catch (\Throwable $e) {
            Log::error('dana approve failed', ['order' => $id, 'error' => $e->getMessage()]);

            return redirect('/admin/dana-orders')->with('dana_flash', 'Gagal memberi koin untuk pesanan ' . $id . '. Cek log.');
        }

        DanaCharge::mark($id, 'paid', $charge->note);

        return redirect('/admin/dana-orders')->with('dana_flash', 'Pesanan ' . $id . ' disetujui, ' . number_format((int) $charge->coins, 0, ',', '.') . ' koin masuk.');
    }

    public function reject(int $id): RedirectResponse
    {
        $charge = DanaCharge::find($id);

        if ($charge === null) {
            abort(404);
        }

        DanaCharge::mark($id, 'rejected', $charge->note);

        return redirect('/admin/dana-orders')->with('dana_flash', 'Pesanan ' . $id . ' ditolak, tidak ada koin yang masuk.');
    }
}
