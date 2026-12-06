<?php

namespace App\Http\Controllers\Tulasi;

use App\Exceptions\NotInfMoneyException;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Laravel\Sanctum\PersonalAccessToken;
use Modules\Wallet\Enum\UserCoinLogType;
use Modules\Wallet\Services\Ledger\CoinCredit;
use Modules\Wallet\Services\Ledger\CoinDebit;

/**
 * Sisi merchant dari API Tulasi (grlive.in).
 *
 * Platform memanggil dua alamat ini untuk setiap pemain:
 * - userInformation: siapa pemainnya dan berapa saldonya
 * - updateBalance: potong taruhan / bayar kemenangan
 * Balasan dikunci dengan kunci publik platform; permintaan dibuka dengan kunci
 * pribadi merchant (TulasiCrypto).
 *
 * Nama kolom di dokumen merchant belum dipegang, jadi pembacaan dibuat longgar
 * (beberapa nama lazim diterima) dan setiap payload dicatat mentah di log
 * `tulasi` supaya pemetaan bisa dipastikan dari panggilan sungguhan, bukan tebakan.
 */
class TulasiController extends Controller
{
    public function userInformation(Request $request)
    {
        return $this->handle($request, 'userInformation', function (array $in) {
            $user = $this->player($in);
            if ($user === null) {
                return ['code' => 1, 'msg' => 'player not found'];
            }

            return ['code' => 0, 'msg' => 'success', 'data' => [
                'userId' => (string) $user->getKey(),
                'nickname' => (string) $user->name,
                'balance' => $this->balance($user),
                'currency' => 'IDR',
            ]];
        });
    }

    public function updateBalance(Request $request)
    {
        return $this->handle($request, 'updateBalance', function (array $in) {
            $user = $this->player($in);
            if ($user === null) {
                return ['code' => 1, 'msg' => 'player not found'];
            }

            $order = $this->orderNo($in);
            $signed = $this->signedAmount($in);

            if ($order === '' || $signed === 0) {
                return ['code' => 2, 'msg' => 'bad payload'];
            }

            $seen = DB::table('tulasi_orders')->where('order_no', $order)->first();
            if ($seen !== null) {
                return ['code' => 0, 'msg' => 'success', 'data' => [
                    'balance' => $this->balance($user),
                    'repeat' => true,
                ]];
            }

            try {
                DB::transaction(function () use ($user, $order, $signed) {
                    if ($signed < 0) {
                        CoinDebit::charge(
                            $user,
                            -$signed,
                            UserCoinLogType::COIN_GAME,
                            'tl:'.$user->getKey().':'.$order,
                            'Tulasi',
                        );
                    } else {
                        CoinCredit::credit(
                            $user,
                            $signed,
                            UserCoinLogType::COIN_GAME,
                            'Tulasi',
                            'tl:'.$user->getKey().':'.$order,
                        );
                    }

                    DB::table('tulasi_orders')->insert([
                        'order_no' => $order,
                        'user_id' => $user->getKey(),
                        'amount' => $signed,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                });
            } catch (NotInfMoneyException) {
                return ['code' => 3, 'msg' => 'insufficient balance', 'data' => [
                    'balance' => $this->balance($user),
                ]];
            }

            return ['code' => 0, 'msg' => 'success', 'data' => ['balance' => $this->balance($user)]];
        });
    }

    /** Daftar game dari platform, dimasukkan ke katalog All Games (tipe yang bisa dibuka app). */
    public function updateGameList(Request $request)
    {
        return $this->handle($request, 'updateGameList', function (array $in) {
            $games = $in['games'] ?? $in['list'] ?? $in['data'] ?? [];
            if (! is_array($games)) {
                return ['code' => 2, 'msg' => 'bad payload'];
            }

            $saved = 0;
            foreach ($games as $game) {
                if (! is_array($game)) {
                    continue;
                }

                $id = (string) ($game['gameId'] ?? $game['game_id'] ?? $game['id'] ?? $game['code'] ?? '');
                $name = (string) ($game['gameName'] ?? $game['game_name'] ?? $game['name'] ?? $game['title'] ?? '');
                $url = (string) ($game['url'] ?? $game['gameUrl'] ?? $game['game_url'] ?? $game['link'] ?? '');
                $image = (string) ($game['image'] ?? $game['icon'] ?? $game['img'] ?? '');

                if ($id === '' || $name === '' || $url === '') {
                    continue;
                }

                DB::table('all_games')->updateOrInsert(
                    ['custom_id' => 'tulasi-'.$id],
                    [
                        'name' => $name,
                        'type' => (int) config('tulasi.game_type', 3),
                        'url' => $url,
                        'mini_url' => $url,
                        'hd_url' => $url,
                        'image' => $image,
                        'screen_mode' => 1,
                        'is_enable' => 1,
                        'updated_at' => now(),
                        'created_at' => now(),
                    ],
                );
                $saved++;
            }

            return ['code' => 0, 'msg' => 'success', 'data' => ['saved' => $saved]];
        });
    }

    /** Pemeriksaan pasang: kunci terbaca atau belum. Tidak membocorkan isi kunci. */
    public function ping()
    {
        $private = config('tulasi.private_key_path');
        $public = config('tulasi.public_key_path');

        return response()->json([
            'ok' => true,
            'merchant_id' => config('tulasi.merchant_id'),
            'private_key' => is_file((string) $private),
            'public_key' => is_file((string) $public),
        ]);
    }

    private function handle(Request $request, string $path, callable $work)
    {
        $body = (string) $request->getContent();
        $payload = TulasiCrypto::open($body);

        // Catatan mentah: dipakai untuk memastikan nama kolom dokumen merchant.
        Log::channel('single')->info('tulasi.'.$path, [
            'body' => mb_substr($body, 0, 4000),
            'opened' => $payload,
        ]);

        if ($payload === null) {
            return response()->json(['code' => 4, 'msg' => 'invalid encrypted payload']);
        }

        $result = $work($payload);

        $sealed = TulasiCrypto::seal($result);
        if ($sealed !== null) {
            return response()->json(['data' => $sealed]);
        }

        // Kunci publik platform belum dipasang: balasan terbuka, cukup untuk uji.
        return response()->json($result);
    }

    private function player(array $in): ?User
    {
        $token = (string) ($in['token'] ?? $in['playerToken'] ?? $in['player_token'] ?? $in['accessToken'] ?? '');
        if ($token !== '') {
            $access = PersonalAccessToken::findToken($token);
            $user = $access?->tokenable;
            if ($user instanceof User) {
                return $user;
            }
        }

        $id = $this->first($in, ['userId', 'user_id', 'uid', 'playerId', 'player_id', 'account', 'username']);
        if ($id === '') {
            return null;
        }

        return User::query()->whereKey((int) preg_replace('/\D/', '', $id))->first();
    }

    private function orderNo(array $in): string
    {
        $order = $this->first($in, [
            'orderNo', 'order_no', 'orderId', 'order_id', 'orderSn', 'order_sn',
            'tradeNo', 'trade_no', 'transactionId', 'transaction_id', 'serialNumber', 'billNo',
        ]);

        return mb_substr(preg_replace('/[^A-Za-z0-9_.:-]/', '', $order), 0, 64);
    }

    /** Nilai bertanda: negatif memotong saldo, positif menambah. */
    private function signedAmount(array $in): int
    {
        $amount = $this->first($in, [
            'amount', 'coin', 'coins', 'money', 'score', 'gold',
            'changeAmount', 'change_amount', 'balanceChange', 'balance_change', 'change',
        ]);

        $value = (int) round((float) preg_replace('/[^0-9.\-]/', '', $amount));
        if ($value === 0) {
            return 0;
        }

        if ($value < 0) {
            return $value;
        }

        // Jenis transaksi: 1/3 taruhan (potong), 2/4/5/6 kemenangan (tambah).
        $type = $this->first($in, ['changeType', 'change_type', 'type', 'rewardType', 'reward_type', 'operate', 'action']);
        $type = (int) preg_replace('/\D/', '', $type);

        return in_array($type, [1, 3], true) ? -$value : $value;
    }

    private function first(array $in, array $keys): string
    {
        foreach ($keys as $key) {
            if (isset($in[$key]) && is_scalar($in[$key]) && (string) $in[$key] !== '') {
                return (string) $in[$key];
            }
        }

        return '';
    }

    private function balance(User $user): int
    {
        return (int) DB::table('users')->where('id', $user->getKey())->value('coin_balance');
    }
}
