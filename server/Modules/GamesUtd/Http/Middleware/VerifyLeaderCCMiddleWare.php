<?php

namespace Modules\GamesUtd\Http\Middleware;

use Modules\GamesUtd\Entities\GameProviderSetting;
use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Laravel\Sanctum\PersonalAccessToken;
use Modules\GamesUtd\Support\WorldGame;
use Modules\GamesUtd\Support\WorldLaunchToken;

class VerifyLeaderCCMiddleWare
{
    public function handle(Request $request, Closure $next)
    {
        $start = microtime(true);

        try {
         
            // decodedPath(): the switch below dispatches on this string, and
            // the router already matched on the decoded one -- reading the raw
            // path lets an encoded request reach the controller and then miss
            // every case.
            $path = ltrim(str_replace('api/', '', $request->decodedPath()), '/');

            // Games reach us on /leader-cc-game/* and authenticate by signing with
            // the provider's app_key. The loop stays a loop over provider codes so
            // a second provider is one entry away, and so a request is accepted on
            // whichever active key its signature matches — the signature is what
            // proves who called. getByCode() returns null when the row does not
            // exist, so guard explicitly (no @ silencer).
            //
            // The world is a caller of its own: its game id is signed with the world's key only (never a provider's), and the world's key signs
            // nothing but the world's game id (it is not in the list a provider's call is checked against), so a leak of one cannot act as the other.
            $isWorld = WorldGame::is($request->input('gameId'));
            $activeKeys = [];
            if ($isWorld) {
                $worldKey = $this->worldKey();
                if ($worldKey !== null) {
                    $activeKeys['utd_world'] = $worldKey;
                }
            } else {
                foreach (['utd'] as $code) {
                    $p = \Modules\GamesUtd\Services\GameProviderSettingService::getByCode($code);
                    if ($p && $p->is_active && !empty($p->app_key)) {
                        $activeKeys[$code] = $p->app_key;
                    }
                }
            }

            if (empty($activeKeys)) {
                return response()->json([
                    'errorCode' => 4005,
                    'errorMsg'  => 'Game is not active now',
                ]);
            }

            // Duplicate orders are handled idempotently in the controller (returns success + balance),
            // so the game never treats a retried-but-already-processed order as an error.

            // The world reads a player and charges one (type 1), nothing else, and the player is a plain whole number.
            if ($isWorld) {
                if (!in_array($path, ['leader-cc-game/change-balance', 'leader-cc-game/get-user-info'], true)) {
                    return response()->json(['errorCode' => 4006, 'errorMsg' => 'Endpoint not allowed for this middleware']);
                }
                if (preg_match('/^[1-9][0-9]{0,17}$/D', (string) (is_scalar($request->input('uid')) ? $request->input('uid') : '')) !== 1
                    || ($path === 'leader-cc-game/change-balance' && (string) $request->input('type') !== '1')) {
                    return response()->json(['errorCode' => 4005, 'errorMsg' => 'Invalid params']);
                }
            }

            // Endpoints carrying a token (get-user-info / change-balance) must prove
            // the token really belongs to that uid. The signature only proves the
            // call came from the games platform — the token is what proves the
            // player. A token that doesn't resolve, or resolves to a DIFFERENT uid,
            // is a mismatch → 10003. (make-up-orders has no token, so it is skipped.)
            if ($isWorld) {
                // the world's token is checked after its signature (below), so a caller without the world's key learns nothing about a token or an order
            } elseif ($request->filled('token') && $request->has('uid')) {
                $userId = $this->findUserByToken($request->token);
                if (!$userId || $userId != $request->uid) {
                    return response()->json([
                        'errorCode' => 10003,
                        'errorMsg' => 'token/uid mismatch'
                    ]);
                }
            }

            switch ($path) {
                case 'leader-cc-game/change-balance':
                    $requiredParams = ['orderId', 'gameId', 'roundId', 'uid', 'coin', 'type', 'rewardType', 'token', 'sign'];
                    foreach ($requiredParams as $p) {
                        if (!$request->has($p)) {
                            return response()->json([
                                'errorCode' => 4005,
                                'errorMsg' => 'Missing signature parameters'
                            ]);
                        }
                    }
                    $rawBase =
                        $request->orderId .
                        $request->gameId .
                        $request->roundId .
                        $request->uid .
                        $request->coin .
                        $request->type .
                        $request->rewardType .
                        $request->token .
                        $request->input('winId', "") .
                        $request->input(\Modules\GamesUtd\Support\ProviderFields::SESSION_REF);
                    break;

                case 'leader-cc-game/get-user-info':
                    $requiredParams = ['gameId', 'uid', 'token', 'sign'];
                    foreach ($requiredParams as $p) {
                        if (!$request->has($p)) {
                            return response()->json([
                                'errorCode' => 4005,
                                'errorMsg' => 'Missing signature parameters'
                            ]);
                        }
                    }
                    $rawBase =
                        $request->gameId .
                        $request->uid .
                        $request->token .
                        $request->input(\Modules\GamesUtd\Support\ProviderFields::SESSION_REF, '');
                    break;

                case 'leader-cc-game/make-up-orders':
                    $requiredParams = ['orderId', 'gameId', 'roundId', 'uid', 'coin', 'rewardType', 'sign'];
                    foreach ($requiredParams as $p) {
                        if (!$request->has($p)) {
                            return response()->json([
                                'errorCode' => 4005,
                                'errorMsg' => 'Missing signature parameters'
                            ]);
                        }
                    }
                    $rawBase =
                        $request->orderId .
                        $request->gameId .
                        $request->roundId .
                        $request->uid .
                        $request->coin .
                        $request->rewardType .
                        $request->input('winId', '') .
                        $request->input(\Modules\GamesUtd\Support\ProviderFields::SESSION_REF, '');
                    break;

                default:
                    return response()->json([
                        'errorCode' => 4006,
                        'errorMsg' => 'Endpoint not allowed for this middleware'
                    ]);
            }

            // Accept the request if its signature matches ANY active provider's
            // key. The first match tells us which provider called; stash it for
            // downstream use (per-provider logic can read game_provider_code).
            if ($isWorld) {
                // the world's fields are joined with a bar and the key is the last one. The fields that move money (orderId = W + a uuid, uid = digits,
                // type = 1, coin = a whole number, all checked before any money moves) hold no bar, so they can not be shifted into one another; the
                // free text fields (roundId, rewardType, token, winId, sessionRef) can hold one, and they move no money.
                $rawBase = $this->worldRawBase($path, $request);
            }
            $suppliedSign = strtolower((string) $request->input('sign'));
            $matchedCode = null;
            foreach ($activeKeys as $code => $key) {
                if (hash_equals(strtolower(md5($rawBase . $key)), $suppliedSign)) {
                    $matchedCode = $code;
                    break;
                }
            }

            if ($matchedCode === null) {
                return response()->json([
                    'errorCode' => 10004,
                    'errorMsg' => 'Verify signature fail'
                ]);
            }

            // The world's game id is read only with the world's own launch token (WorldLaunchToken): not a Sanctum token, not cached, the
            // player's own and short-lived, and it is required (an empty one is no token). A session token, a provider's token or another
            // player's token is a mismatch. The one thing that needs no token: a repeat of a charge this same player already paid for this
            // same amount (the world repeats an unanswered charge, and the player may have entered again since); it moves nothing, and the
            // uid still has to be right. Both are looked at only once the world's signature matched.
            if ($isWorld
                && !($path === 'leader-cc-game/change-balance' && $this->worldOrderPaidBy($request))
                && !WorldLaunchToken::valid((string) $request->input('token', ''), (int) $request->uid)) {
                return response()->json([
                    'errorCode' => 10003,
                    'errorMsg' => 'token/uid mismatch'
                ]);
            }

            $request->attributes->set('game_provider_code', $matchedCode);

            $response = $next($request);
        } catch (\Throwable $e) {
            // the cause goes to the log, never to the caller
            Log::error('leader-cc middleware failed', ['exception' => get_class($e), 'message' => $e->getMessage()]);

            return response()->json([
                'errorCode' => 5000,
                'errorMsg' => 'Internal server error',
            ]);
        }

        $duration = microtime(true) - $start;


        return $response;
    }

    /**
     * Cache key for a token->user resolution. Public and static because token
     * revocation happens outside this middleware (regenerating the UTD test
     * account) and must forget the exact same key — one derivation, one source.
     */
    public static function tokenCacheKey(string $token): string
    {
        $token = urldecode($token);
        $plainToken = strpos($token, '|') !== false
            ? explode('|', $token, 2)[1]
            : $token;

        // Hashed so the raw token never lands in the cache store.
        return 'leadercc:token:' . hash('sha256', $plainToken);
    }

    /**
     * A retry of a world charge this same player already paid for this same amount moves nothing (the controller answers the current balance),
     * so it needs no launch token at all: the world server repeats an unanswered charge minutes or hours later, when the token may have expired
     * or been replaced by a new entry. Looked up only after the world's signature matched; any other payer, amount or order still needs a live token.
     */
    private function worldOrderPaidBy(Request $request): bool
    {
        $orderId = (string) $request->input('orderId');
        $coin = $request->input('coin');
        if ($orderId === '' || !is_scalar($coin) || preg_match('/^[1-9][0-9]{0,17}$/D', (string) $coin) !== 1) {
            return false;
        }

        return DB::table('f_games_utd__world_purchases')
            ->where('order_hash', hash('sha256', $orderId))
            ->where('user_id', (int) $request->input('uid'))
            ->where('coins', (int) $coin)
            ->exists();
    }

    /** The world's own signing key (config games_world.key, set per customer); nothing shorter than 16 characters counts as a key. */
    private function worldKey(): ?string
    {
        $key = config('games_world.key');

        return is_string($key) && strlen($key) >= 16 ? $key : null;
    }

    /** The string the world signs: the call's fields in the provider's order, with a bar after each; the caller appends the key. */
    private function worldRawBase(string $path, Request $request): string
    {
        $fields = $path === 'leader-cc-game/get-user-info'
            ? [$request->gameId, $request->uid, $request->token, $request->input(\Modules\GamesUtd\Support\ProviderFields::SESSION_REF, '')]
            : [$request->orderId, $request->gameId, $request->roundId, $request->uid, $request->coin, $request->type, $request->rewardType,
                $request->token, $request->input('winId', ''), $request->input(\Modules\GamesUtd\Support\ProviderFields::SESSION_REF)];

        return implode('|', array_map(fn ($f) => is_scalar($f) ? (string) $f : '', $fields)) . '|';
    }
    public function findUserByToken($token): mixed
    {
        $token = urldecode($token);
        if (strpos($token, '|') !== false) {
            [$_, $plainToken] = explode('|', $token, 2);
        } else {
            $plainToken = $token;
        }

        // The game client fires consecutive batches with the SAME token. Cache the
        // token->user resolution briefly so we don't hit personal_access_tokens on
        // every request (cuts a Sanctum query per call). A miss is cached as a
        // sentinel so invalid tokens don't repeatedly query either.
        $cacheKey = self::tokenCacheKey($token);

        $resolved = Cache::remember($cacheKey, 60, function () use ($plainToken) {
            $personalToken = PersonalAccessToken::findToken($plainToken);
            // Sentinel 0 = "no such token" (Cache::remember treats null as a miss
            // and would re-run the resolver every time).
            return $personalToken ? $personalToken->tokenable_id : 0;
        });

        return $resolved === 0 ? null : $resolved;
    }




}
