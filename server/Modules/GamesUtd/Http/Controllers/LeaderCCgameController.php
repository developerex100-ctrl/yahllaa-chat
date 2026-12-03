<?php

namespace Modules\GamesUtd\Http\Controllers;

use App\Exceptions\NotInfMoneyException;
use App\Helpers\Common;
use App\Models\User;
use App\Http\Controllers\Controller;
use Illuminate\Database\QueryException;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Validator;
use Modules\GamesUtd\Support\WinMarker;
use Modules\GamesUtd\Support\WorldGame;
use Modules\Wallet\Enum\UserCoinLogType;
use Modules\Wallet\Services\Ledger\CoinCredit;
use Modules\Wallet\Services\Ledger\CoinDebit;
use Modules\Wallet\Services\Ledger\LedgerKey;

class LeaderCCgameController extends Controller
{

    private function json($errorCode = 0, $message = 'success', $data = [])
    {
        return response()->json([
            'errorCode' => $errorCode,
            'errorMsg'  => $message,
            'data'      => $data
        ]);
    }

    /**
     * #521: durable once-only claim for a provider order, taken INSIDE the same
     * DB transaction as the balance change. The (endpoint, order_id) unique
     * index of game_processed_orders is the source of truth: two concurrent
     * deliveries serialise on the index, the loser sees a duplicate key after
     * the winner commits (or takes the claim itself if the winner rolled back).
     * One claim is shared by change-balance and make-up-orders, as the old
     * Cache key was, so a make-up for an order change-balance already settled
     * is a duplicate too.
     *
     * The order id is stored as its sha256: the column is 191 chars and
     * case-insensitive (utf8mb4_unicode_ci), while the provider's ids are
     * case-sensitive and may exceed 191 chars. A raw insert would either
     * truncate/fail or treat "AbC" and "abc" as the same order and drop a credit.
     *
     * @return bool true when THIS call claimed the order, false on a replay
     */
    private function claimOrder(string $orderId): bool
    {
        try {
            DB::table('game_processed_orders')->insert([
                'endpoint'   => 'leadercc_wallet',
                'order_id'   => hash('sha256', $orderId),
                'created_at' => now(),
            ]);

            return true;
        } catch (QueryException $e) {
            // MySQL/MariaDB 1062 = duplicate entry. Anything else (a NOT NULL or
            // FK failure, a lost connection) is a real error, not a replay.
            if ((int) ($e->errorInfo[1] ?? 0) === 1062) {
                return false;
            }

            throw $e;
        }
    }

    /**
     * The player's bet, taken through the wallet's debit of a merged type (CoinDebit::chargeMerged: the conditional UPDATE, the history line and the
     * coin ledger line together, inside the caller's transaction, so they leave with the coins or not at all). COIN_GAME is merged, so there is no
     * per-row key: the once-only guard is the order claim the caller took in the same transaction.
     *
     * @return int the balance after the bet
     * @throws HttpResponseException 4004 when the balance does not cover it
     */
    private function takeBet(int $uid, int $coin): int
    {
        $user = User::withoutProfileAppends()->find($uid);
        // A bet above what one wallet call may move (LedgerKey::MAX_COINS_PER_CALL) can never be covered by a balance: the provider's own "cannot pay" refusal, not a server error it would retry.
        if ($user === null || $coin > LedgerKey::MAX_COINS_PER_CALL) {
            throw new HttpResponseException($this->json(4004, 'Insufficient game coins'));
        }

        try {
            return CoinDebit::chargeMerged($user, $coin, UserCoinLogType::COIN_GAME);
        } catch (NotInfMoneyException) {
            throw new HttpResponseException($this->json(4004, 'Insufficient game coins'));
        }
    }

    /** Whether the world's own line says this order was paid by this player for exactly this amount. */
    private function worldOrderIsPaidBy(int $uid, int $coin, string $orderId): bool
    {
        return $orderId !== '' && DB::table('f_games_utd__world_purchases')
            ->where('order_hash', hash('sha256', $orderId))
            ->where('user_id', $uid)
            ->where('coins', $coin)
            ->exists();
    }

    /**
     * A world purchase, charged through the wallet's keyed debit (`wallet.charge_coins`) under the reason `games-world-purchase` that the
     * games_world feature registers; the key is the world's order id, so a repeat of the order never charges twice. A balance that is short, a
     * world that is off (no owner answers) and an amount above what one wallet call may move are the provider's own "cannot pay" refusal; an order id that is not W + a uuid, or a key that already holds another operation, is refused (4005).
     *
     * @return int the balance after the charge
     */
    private function takeWorldPurchase(int $uid, int $coin, string $orderId): int
    {
        // the world's server makes the order id (W + a uuid); one that comes in any other shape is not its order
        if (preg_match('/^W[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/D', $orderId) !== 1) {
            throw new HttpResponseException($this->json(4005, 'Invalid params'));
        }
        $key = 'gw:order:' . $orderId;
        $user = User::withoutProfileAppends()->find($uid);
        if ($user === null || $coin > LedgerKey::MAX_COINS_PER_CALL) {
            throw new HttpResponseException($this->json(4004, 'Insufficient game coins'));
        }
        // the reason is registered by games_world: with it closed the wallet does not know the reason, which is a clear refusal and not a server error
        if (!\App\Services\AppFeatureService::isEnable('games_world')) {
            throw new HttpResponseException($this->json(4004, 'World purchases are closed'));
        }
        try {
            $charged = \App\Support\FeatureCalls::call('wallet.charge_coins', null, $user, $coin, 'games-world-purchase', $key);
        } catch (\Modules\Wallet\Services\Ledger\IdempotencyKeyConflict) {
            // the wallet's key (kept per payer) already holds another operation of this player, e.g. another amount: a refusal, never a success
            throw new HttpResponseException($this->json(4005, 'Invalid params'));
        }
        if ($charged === null) {
            throw new HttpResponseException($this->json(4004, 'Insufficient game coins'));
        }

        return (int) $charged['balance'];
    }

    /**
     * The provider's payout, added through CoinCredit (the addition by the database, the history line and the ledger line in the caller's
     * transaction, the caches and new_gift after commit).
     *
     * @return int the balance after the win
     * @throws HttpResponseException 10003 when the player is gone
     */
    private function payWin(int $uid, int $coin): int
    {
        $user = User::withoutProfileAppends()->find($uid);
        if ($user === null) {
            throw new HttpResponseException($this->json(10003, 'User not found'));
        }

        return (int) CoinCredit::credit($user, $coin, UserCoinLogType::COIN_GAME);
    }

    private function safe(callable $fn)
    {
        try {
            return $fn();
        } catch (\Throwable $e) {
            Log::error('LeaderCC failed', \App\Support\FailureForLog::of($e));

            return $this->json(500, 'Server error');
        }
    }


    public function userInformation(Request $request)
    {
        return $this->safe(function () use ($request) {

            if (!$request->uid || !$request->gameId || !$request->token) {
                return $this->json(4005, 'Missing parameters');
            }

            $user = User::with(['profile:id,user_id,avatar', 'UserVip:id,user_id,level'])
                ->select('id', 'name', 'coin_balance')
                ->find($request->uid);

            if (!$user) {
                return $this->json(10003, 'user not found');
            }

            return $this->json(0, 'success', [
                'uid'      => $user->id,
                'nickname' => $user->name,
                'avatar'   => getImagePath(\App\Support\Avatar::of($user)),
                'coin'     => $user->coin_balance,
                'vipLevel' => $user->UserVip->level ?? 0,
                'water' => @$user->gamePercentage->percentageGame->percentage_game ?? 2.00,


            ]);
        });
    }


    public function updateGameCoin(Request $request)
    {
        return $this->safe(function () use ($request) {

            $required = ['orderId', 'gameId', 'roundId', 'uid', 'coin', 'type', 'rewardType', 'token', 'sign'];
            $missing = array_filter($required, fn($r) => !$request->filled($r) && $request->input($r) !== "0");
            if ($missing) return $this->json(4005, 'Invalid params');

            $type = (int)$request->type;
            if (!in_array($type, [1, 2])) {
                return $this->json(4005, 'Invalid type');
            }

            // the world's amount is a whole positive number written as such: read before any cast, so "400.5", "1e3", "-5" and an array are never rounded into a charge
            if (WorldGame::is($request->input('gameId')) && (! is_scalar($request->input('coin')) || preg_match('/^[1-9][0-9]{0,17}$/', (string) $request->input('coin')) !== 1)) {
                return $this->json(4005, 'Invalid params');
            }

            // The world only charges: a win (type 2) on its game id would put coins in a wallet with no charge behind them and no trace in the
            // games' record, so it is refused before anything else.
            if (WorldGame::is($request->input('gameId')) && $type !== 1) {
                return $this->json(4005, 'Invalid type');
            }

            $uid      = (int) $request->uid;
            $coin     = abs((int) $request->coin);

            // Existence is settled here, before any amount logic, so a zero-row
            // update below can only ever mean one thing.
            $current = DB::table('users')->where('id', $uid)->value('coin_balance');
            if ($current === null) {
                return $this->json(10003, 'User not found');
            }

            // A zero-value call must change nothing and still succeed with the
            // current balance. It has to be answered BEFORE the sufficiency
            // check: `coin_balance - 0` matches the row but updates no columns, and MySQL
            // reports 0 affected rows — which the check below would otherwise
            // read as an empty wallet and reject with 4004.
            if ($coin === 0) {
                return $this->json(0, 'success', ['coins' => (int) $current]);
            }

            // a repeat of a world order this player already paid (same payer, same amount) is answered before any switch: it moves nothing, and a
            // closed games switch must not turn a paid order into a refusal the world would read as "not paid"
            if (WorldGame::is($request->input('gameId')) && $this->worldOrderIsPaidBy($uid, $coin, (string) $request->orderId)) {
                return $this->json(0, 'success', ['coins' => (int) $current]);
            }

            // #434: games switch closed = no new bets. Only the debit (type 1) is
            // refused; winnings (type 2) and make-up-orders still settle. 4004 is
            // the provider's own "cannot pay" refusal.
            if ($type === 1 && !\App\Services\AppFeatureService::isEnable('games')) {
                return $this->json(4004, 'Games are closed');
            }

            // Atomic claim + balance change + ledger insert in a short transaction
            // (no row lock held across I/O). The claim comes first so a replay
            // touches nothing; every refusal throws so the claim rolls back with
            // the rest and the provider's retry can still succeed (a plain
            // `return` inside DB::transaction would COMMIT the claim).
            try {
                $result = DB::transaction(function () use ($uid, $coin, $type, $request) {
                    // a world order is claimed in its own namespace: no other call (a make-up order, another game) can take a world order id first
                    if (!$this->claimOrder(WorldGame::is($request->input('gameId')) ? 'world|' . $request->orderId : (string) $request->orderId)) {
                        return ['dup' => true];
                    }

                    // the world's purchase is charged under the world's own ledger type (declared by games_world), not as a game bet
                    $after = WorldGame::is($request->input('gameId'))
                        ? $this->takeWorldPurchase($uid, $coin, (string) $request->orderId)
                        : ($type == 1 ? $this->takeBet($uid, $coin) : $this->payWin($uid, $coin));

                    // a world purchase is not a bet: the wallet moved and the order is claimed, but nothing is written to the games' own
                    // record, so the ranking, the profit and the win marks never see it
                    if (WorldGame::is($request->input('gameId'))) {
                        // the line that ties this order to its payer (a retry of it is answered only for the same player)
                        DB::table('f_games_utd__world_purchases')->insert([
                            'user_id'    => $uid,
                            'order_hash' => hash('sha256', (string) $request->orderId),
                            'coins'      => $coin,
                            'created_at' => now(),
                        ]);

                        return ['after' => $after];
                    }

                    DB::table('coin_game_users')->insert([
                        'user_id'          => $uid,
                        'coins'            => $coin,
                        'app_profit_coins' => $coin,
                        'type'             => $type == 1 ? 0 : 1,
                        'game_id'          => $request->gameId,
                        'round_id'         => $request->roundId,
                        'order_id'         => $request->orderId,
                        'created_at'       => now(),
                        'updated_at'       => now()
                    ]);

                    // the win is described for the admin (a win with no bet before it is paid all the same); the balance and the answer do not depend on it
                    if ($type == 2) {
                        WinMarker::record($uid, (string) $request->orderId, $request->gameId, $request->roundId, (int) $request->rewardType, $coin, WinMarker::SOURCE_CHANGE_BALANCE);
                    }

                    return ['after' => $after];
                });
            } catch (HttpResponseException $e) {
                return $e->getResponse();
            }

            if (isset($result['dup']) && WorldGame::is($request->input('gameId')) && !$this->worldOrderIsPaidBy($uid, $coin, (string) $request->orderId)) {
                // the order id is claimed, but not by this payer for this amount (or by no world line at all): never a success, nothing moves
                return $this->json(4005, 'Invalid params');
            }

            if (isset($result['dup'])) {
                // Replay of an order already settled (a retry of a 504'd-but-committed
                // call, a concurrent twin, or a delivery after any delay): answer
                // success with the current balance and move nothing. Never 4005 --
                // the provider retries on every answer except 4005.
                $coinBalance = DB::table('users')->where('id', $uid)->value('coin_balance');
                return $coinBalance === null
                    ? $this->json(10003, 'User not found')
                    : $this->json(0, 'success', ['coins' => (int) $coinBalance]);
            }

            $amountAfter = $result['after'];

            // a round played: the bet of a game round settled (the debit; the provider calls nothing for a lost round's end), counted once per order
            if (WorldGame::is($request->input('gameId'))) {
                return $this->json(0, 'success', ['coins' => $amountAfter]);
            }

            if ($type == 1) {
                \App\Events\Users\UserActivity::dispatchAfterCommit($uid, 'games.match_played', 'games', 1, null, 'games.' . $request->orderId);
            }

            // Feed the real-time Redis leaderboard on wins (request type == 2 ->
            // coin_game_users.type == 1). Never let ranking bookkeeping fail the
            // wallet path; game:backfill-ranking reconciles any miss within 15 min.
            if ($type == 2) {
                try {
                    \App\Support\FeatureCalls::call('ranking_feed.game_played', null, $uid, $coin);
                } catch (\Throwable $e) {
                    Log::warning('GameRanking recordPlay failed', ['uid' => $uid, 'err' => $e->getMessage()]);
                }
            }

            // Broadcast big wins (rare) — eager loads only here, outside the critical path
            $gameMapWinCoins = Common::getConfig('game_map_win_coins') ?? 10000;
            if ($type == 2 && $coin >= $gameMapWinCoins) {
                $user = User::with([
                    'profile:id,user_id,avatar',
                    'nowGame:id,image',
                ])->find($uid);

                if ($user) {
                    $d = [
                        "messageContent" => [
                            "message" => "SBG",
                            "event"   => "game.win.event",
                            'uImage'  => \App\Support\Avatar::of($user) ?? 0,
                            'uName'   => $user->name ?? '',
                            'coins'   => numToStringNew($coin),
                            "gImage"  => @$user->nowGame?->image
                        ]
                    ];

                    dispatchJobToQueue(new \Modules\GamesUtd\Jobs\BroadcastGameWin($d), 'heavyProcessing');
                }
            }

            return $this->json(0, 'success', [
                'coins' => $amountAfter
            ]);
        });
    }


    public function makeUpOrders(Request $request)
    {
        return $this->safe(function () use ($request) {

            $validator = Validator::make($request->all(), [
                'orderId'     => 'required',
                'gameId'      => 'required',
                'roundId'     => 'required',
                'uid'         => 'required',
                'coin'        => 'required|numeric',
                'rewardType'  => 'required|integer',
                'sign'        => 'required'
            ]);

            if ($validator->fails()) {
                return $this->json(4005, 'Missing or invalid parameters', $validator->errors());
            }

            // The world never uses make-up-orders (its server repeats change-balance with the same order id), and this call carries no
            // token to prove the world ability with: refused with a fixed answer, so a signed provider cannot move coins outside the games' record.
            if (WorldGame::is($request->input('gameId'))) {
                return $this->json(4005, 'Invalid params');
            }

            $uid      = (int) $request->uid;
            $coin     = abs((int) $request->coin);

            // make-up-orders carries no token by design, so the player is found by
            // uid alone. Resolve them here rather than inferring absence from an
            // update that changed no columns (coin=0, or new_gift already 1).
            $current = DB::table('users')->where('id', $uid)->value('coin_balance');
            if ($current === null) {
                return $this->json(10003, 'user not found');
            }

            if ($coin === 0) {
                return $this->json(0, 'success', ['coin' => (int) $current]);
            }

            try {
                $result = DB::transaction(function () use ($uid, $coin, $request) {
                    if (!$this->claimOrder((string) $request->orderId)) {
                        return ['dup' => true];
                    }
    
                    $after = $this->payWin($uid, $coin);

                    DB::table('coin_game_users')->insert([
                        'user_id'    => $uid,
                        'coins'      => $coin,
                        'app_profit_coins' => $coin,
                        'type'       => 1,
                        'game_id'    => $request->gameId,
                        'round_id'   => $request->roundId,
                        'order_id'   => $request->orderId,
                        'created_at' => now(),
                        'updated_at' => now()
                    ]);

                    WinMarker::record($uid, (string) $request->orderId, $request->gameId, $request->roundId, (int) $request->rewardType, $coin, WinMarker::SOURCE_MAKE_UP);

                return ['after' => $after];
            });
            } catch (HttpResponseException $e) {
                return $e->getResponse();
            }

            if (isset($result['dup'])) {
                // Replay: already settled, move nothing, answer success (never 4005).
                $coinBalance = DB::table('users')->where('id', $uid)->value('coin_balance');
                return $this->json(0, 'success', ['coin' => (int) ($coinBalance ?? 0)]);
            }

            $amountAfter = $result['after'];
            // makeUpOrders always inserts a coin_game_users row with type=1 (win) —
            // feed the real-time Redis leaderboard (failure here must never fail
            // the wallet path; the 15-min reconcile covers any miss).
            try {
                \App\Support\FeatureCalls::call('ranking_feed.game_played', null, $uid, $coin);
            } catch (\Throwable $e) {
                Log::warning('GameRanking recordPlay failed', ['uid' => $uid, 'err' => $e->getMessage()]);
            }

            return $this->json(0, 'success', ['coin' => $amountAfter]);
        });
    }

}
