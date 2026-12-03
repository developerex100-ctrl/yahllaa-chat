<?php

namespace Modules\Games\Tests\Feature\Regression;

use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

/**
 * POST /api/testCharge used to write the caller's own claimed amount straight onto users.total_charge_coins: no receipt, no purchase
 * token, not one coin_logs row. Any signed-in account could hand itself a recharge balance, and that balance opens the games (a recharge
 * condition reads it). The route and its controller method are gone; this keeps the route from coming back. (The games no longer read
 * the recharge balance themselves; the feature that registers the recharge condition does.)
 */
class TestChargeRouteIsGoneTest extends TestCase
{
    use DatabaseTransactions;
    use \Modules\Games\Tests\Support\RequiresFeatures;

    public function test_a_signed_in_account_cannot_hand_itself_a_recharge_balance(): void
    {
        $this->requireFeatures('Wallet');
        $user = User::factory()->create(['total_charge_coins' => 0, 'sub_charger_coins' => 0]);
        $token = $user->createToken('test-token')->plainTextToken;

        $response = $this->withHeaders(['Authorization' => 'Bearer ' . $token, 'Accept' => 'application/json'])
            ->postJson('/api/testCharge', ['amount' => 5_000_000]);

        $this->assertContains(
            $response->status(),
            [404, 405],
            'POST /api/testCharge must not resolve to anything. If this route is ever reintroduced, any signed-in account can hand itself a recharge balance.'
        );
        $this->assertSame(0, (int) $user->fresh()->total_charge_coins, 'the recharge counter is untouched by a request that carried no payment');
        $this->assertSame(0, DB::table('coin_logs')->where('user_id', $user->id)->count(), 'and no payment record was invented either');
    }
}
