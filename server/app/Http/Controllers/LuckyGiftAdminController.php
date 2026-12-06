<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Lucky\LuckyGift;
use App\Models\Config;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\View\View;
use Modules\Gifts\Entities\Gift;

/**
 * The lucky gift's one panel page: the pool, the shares, which gifts are lucky, and the rounds that
 * were played. Everything it writes is what the draw itself reads, so there is no second copy of a
 * setting anywhere.
 */
final class LuckyGiftAdminController extends Controller
{
    public function index(): View
    {
        $pool = DB::table('lucky_gift_pool')->where('id', 1)->first();

        return view('lucky.index', [
            'pool' => $pool,
            'rounds' => DB::table('lucky_gift_rounds')->orderByDesc('id')->limit(50)->get(),
            'gifts' => Gift::query()->get(['id', 'name', 'price']),
            'ids' => LuckyGift::giftIds(),
            'odds' => LuckyGift::oddsText(),
            'totals' => [
                'count' => (int) DB::table('lucky_gift_rounds')->count(),
                'bet' => (int) DB::table('lucky_gift_rounds')->sum('bet_total'),
                'win' => (int) DB::table('lucky_gift_rounds')->sum('win_total'),
                'app' => (int) DB::table('lucky_gift_rounds')->sum('app_cut'),
                'host' => (int) DB::table('lucky_gift_rounds')->sum('host_cut'),
            ],
        ]);
    }

    public function save(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'gift_ids' => ['nullable', 'string', 'max:200'],
            'app_share_bps' => ['required', 'integer', 'min:0', 'max:5000'],
            'host_share_bps' => ['required', 'integer', 'min:0', 'max:5000'],
            'daily_win_cap' => ['required', 'integer', 'min:0'],
            'winning_sound_threshold' => ['required', 'integer', 'min:0'],
            'odds' => ['nullable', 'string', 'max:200'],
        ]);

        // Only pairs the draw can actually read are stored, so a typo in the panel cannot quietly
        // turn the table into "everything zonk".
        $odds = [];
        foreach (explode(',', (string) ($data['odds'] ?? '')) as $pair) {
            $bits = explode(':', trim($pair));
            if (count($bits) !== 2) {
                continue;
            }
            $multiple = (int) trim($bits[0]);
            $weight = (int) trim($bits[1]);
            if ($multiple > 0 && $weight > 0) {
                $odds[] = $multiple . ':' . $weight;
            }
        }
        if ($odds !== []) {
            Config::updateOrCreate(['name' => 'lucky_odds'], ['value' => implode(',', $odds)]);
        }

        $ids = [];
        foreach (explode(',', (string) ($data['gift_ids'] ?? '')) as $piece) {
            $id = (int) trim($piece);
            if ($id > 0) {
                $ids[] = $id;
            }
        }

        Config::updateOrCreate(['name' => 'lucky_gift_ids'], ['value' => implode(',', $ids)]);
        DB::table('lucky_gift_pool')->where('id', 1)->update([
            'app_share_bps' => (int) $data['app_share_bps'],
            'host_share_bps' => (int) $data['host_share_bps'],
            'daily_win_cap' => (int) $data['daily_win_cap'],
            'winning_sound_threshold' => (int) $data['winning_sound_threshold'],
            'updated_at' => now(),
        ]);

        return redirect('/admin/lucky-gifts')->with('lucky_flash', 'Pengaturan lucky gift disimpan.');
    }

    /** Sets the pool balance outright, for the owner who wants to seed a jackpot before launch. */
    public function pool(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'balance' => ['required', 'integer', 'min:0'],
        ]);

        DB::table('lucky_gift_pool')->where('id', 1)->update([
            'balance' => (int) $data['balance'],
            'updated_at' => now(),
        ]);

        return redirect('/admin/lucky-gifts')->with('lucky_flash', 'Saldo kolam diset.');
    }
}
