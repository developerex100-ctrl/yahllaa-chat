<?php

namespace App\Http\Controllers\Tulasi;

use App\Exceptions\NotInfMoneyException;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Laravel\Sanctum\PersonalAccessToken;
use Modules\Wallet\Enum\UserCoinLogType;
use Modules\Wallet\Services\Ledger\CoinCredit;
use Modules\Wallet\Services\Ledger\CoinDebit;

/**
 * Sisi merchant API Tulasi (grlive.in), mengikuti panduan merchant mereka:
 * - POST userInformation: siapa pemainnya dan berapa saldonya, dicari lewat token.
 * - POST updateBalance: potong (type 0) / tambah (type 1) saldo koin, idempoten per transactionId.
 * - POST updateGameList: daftar game dari platform, dimasukkan ke katalog All Games.
 * Balasan selalu {code, msg, data}, code 1 sukses dan 0 gagal, dan isi data
 * dikunci dengan kunci publik platform.
 */
class TulasiController extends Controller
{
    /** Pemain + saldo. Dipanggil platform setiap game dibuka. */
    public function userInformation(Request $request)
    {
        return $this->handle($request, 'userInformation', function (array $in) {
            $user = $this->byToken((string) ($in['token'] ?? ''));
            if ($user === null) {
                return $this->fail('user not found');
            }

            return $this->ok([
                'id' => (int) $user->getKey(),
                'coin' => $this->balance($user),
                'gameCoin' => 0,
                'nickname' => (string) ($user->name ?? ''),
                'avatar' => (string) ($user->avatar ?? ''),
            ]);
        });
    }

    /** Potong taruhan dan bayar kemenangan. */
    public function updateBalance(Request $request)
    {
        return $this->handle($request, 'updateBalance', function (array $in) {
            $user = $this->byToken((string) ($in['token'] ?? ''));
            if ($user === null) {
                return $this->fail('user not found');
            }

            $uid = (int) ($in['uid'] ?? 0);
            if ($uid !== (int) $user->getKey()) {
                return $this->fail('token and uid mismatch');
            }

            $txn = mb_substr(preg_replace('/[^A-Za-z0-9_.:-]/', '', (string) ($in['transactionId'] ?? '')), 0, 64);
            if ($txn === '') {
                return $this->fail('missing transactionId');
            }

            // Idempoten: transaksi yang sama tidak memotong atau membayar dua kali.
            if (DB::table('tulasi_orders')->where('order_no', $txn)->exists()) {
                return $this->ok(['id' => (int) $user->getKey(), 'coin' => $this->balance($user)]);
            }

            $type = (int) ($in['type'] ?? -1);
            $amount = (int) ($in['coin'] ?? 0);

            if ($type === 0) {
                // Aturan panduan: tolak potongan bila ronde sudah lewat atau permintaan basi.
                $nowMs = $this->nowMs();
                $end = (int) ($in['gameEndTimestamp'] ?? 0);
                if ($end > 0 && $nowMs >= $end) {
                    return $this->fail('game timeout');
                }
                $sent = (int) ($in['timestamp'] ?? 0);
                if ($sent > 0 && abs($nowMs - $sent) > 2000) {
                    return $this->fail('game timeout');
                }
            }

            if ($type === 2 || $type === 3) {
                // Koin game selalu 0 di sisi kami, jadi tidak ada yang bisa dipotong atau ditambah.
                return $this->fail('game coin is not used');
            }

            if (($type !== 0 && $type !== 1) || $amount < 1) {
                return $this->fail('bad payload');
            }

            try {
                DB::transaction(function () use ($user, $type, $amount, $txn) {
                    if ($type === 0) {
                        CoinDebit::charge($user, $amount, UserCoinLogType::COIN_GAME, 'tulasi:'.$txn, 'Tulasi');
                    } else {
                        CoinCredit::credit($user, $amount, UserCoinLogType::COIN_GAME, 'Tulasi', 'tulasi:'.$txn);
                    }

                    DB::table('tulasi_orders')->insert([
                        'order_no' => $txn,
                        'user_id' => $user->getKey(),
                        'amount' => $type === 0 ? -$amount : $amount,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                });
            } catch (NotInfMoneyException) {
                return $this->fail('insufficient balance');
            } catch (UniqueConstraintViolationException) {
                return $this->ok(['id' => (int) $user->getKey(), 'coin' => $this->balance($user)]);
            }

            return $this->ok(['id' => (int) $user->getKey(), 'coin' => $this->balance($user)]);
        });
    }

    /** Daftar game resmi dari platform, masuk ke katalog All Games. */
    public function updateGameList(Request $request)
    {
        return $this->handle($request, 'updateGameList', function (array $in) {
            // Badan permintaan langsung berupa array game, bukan {gameList: [...]}.
            $games = array_is_list($in) ? $in : ($in['games'] ?? $in['list'] ?? []);

            $saved = 0;
            foreach ($games as $game) {
                if (! is_array($game)) {
                    continue;
                }

                $id = (string) ($game['id'] ?? '');
                $name = (string) ($game['name'] ?? '');
                $ident = (string) ($game['gameIdentification'] ?? '');
                if ($id === '' || $name === '' || $ident === '') {
                    continue;
                }

                $domain = rtrim((string) ($game['gameDomain'] ?? config('tulasi.game_domain')), '/');
                if ($domain === '') {
                    $domain = rtrim((string) config('tulasi.game_domain'), '/');
                }

                $url = $domain.'/'.$ident.'/?merchant='.config('tulasi.merchant_id')
                    .'&gameId='.$id.'&size=2&roomId=111&lang=id';

                // Platform mengirim image sebagai path relatif tanpa domain, dan
                // menyarankan logonya disalin ke server sendiri supaya tautannya
                // tidak berubah. Bila gagal diunduh, pakai URL platform apa adanya.
                $rawImage = (string) ($game['image'] ?? '');
                $image = '';
                if ($rawImage !== '') {
                    $remote = str_starts_with($rawImage, 'http') ? $rawImage : $domain.'/'.ltrim($rawImage, '/');
                    $image = $this->storeLogo($remote, $id) ?? $remote;
                }

                // status hanya dikirim kalau ada; tanpa status, game dianggap aktif.
                $enabled = array_key_exists('status', $game) ? ((int) $game['status'] === 1) : true;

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
                        'is_enable' => $enabled ? 1 : 0,
                        'updated_at' => now(),
                        'created_at' => now(),
                    ],
                );
                $saved++;
            }

            return ['code' => 1, 'msg' => 'success', 'data' => '', 'saved' => $saved];
        });
    }

    /** Menyalin logo game ke public/games supaya tautannya milik server sendiri. */
    private function storeLogo(string $remote, string $id): ?string
    {
        try {
            $response = Http::timeout(15)->get($remote);
            if (! $response->successful()) {
                return null;
            }

            $body = $response->body();
            if ($body === '' || strlen($body) > 3_000_000) {
                return null;
            }

            $dir = public_path('games');
            if (! is_dir($dir) && ! @mkdir($dir, 0755, true) && ! is_dir($dir)) {
                return null;
            }

            $name = 'tulasi-'.$id.'.png';
            if (@file_put_contents($dir.'/'.$name, $body) === false) {
                return null;
            }

            return url('games/'.$name);
        } catch (\Throwable) {
            return null;
        }
    }

    /** Pemeriksaan pasang: kunci terbaca atau belum, tanpa membocorkan isinya. */
    public function ping()
    {
        return response()->json([
            'ok' => true,
            'merchant_id' => config('tulasi.merchant_id'),
            'private_key' => is_file((string) config('tulasi.private_key_path')),
            'public_key' => is_file((string) config('tulasi.public_key_path')),
            'orders' => DB::table('tulasi_orders')->count(),
        ]);
    }

    private function handle(Request $request, string $path, callable $work)
    {
        $body = (string) $request->getContent();
        $payload = TulasiCrypto::open($body);

        Log::info('tulasi.'.$path, [
            'body' => mb_substr($body, 0, 2000),
            'opened' => $payload,
        ]);

        if ($payload === null) {
            return response()->json(['code' => 0, 'msg' => 'invalid encrypted payload']);
        }

        $result = $work($payload);
        $data = $result['data'] ?? null;

        // Gagal: balasan tanpa data, sesuai contoh Failure.
        if ((int) ($result['code'] ?? 0) !== 1) {
            return response()->json(['code' => 0, 'msg' => (string) ($result['msg'] ?? 'error')]);
        }

        // updateGameList menjawab data string kosong, bukan blok terkunci.
        if (! is_array($data)) {
            return response()->json(['code' => 1, 'msg' => (string) ($result['msg'] ?? 'success'), 'data' => '']);
        }

        $sealed = TulasiCrypto::seal($data);
        if ($sealed === null) {
            return response()->json(['code' => 0, 'msg' => 'platform public key missing']);
        }

        return response()->json(['code' => 1, 'msg' => (string) ($result['msg'] ?? 'success'), 'data' => $sealed]);
    }

    private function ok(array $data): array
    {
        return ['code' => 1, 'msg' => 'success', 'data' => $data];
    }

    private function fail(string $msg): array
    {
        return ['code' => 0, 'msg' => $msg];
    }

    private function byToken(string $token): ?User
    {
        if ($token === '') {
            return null;
        }

        $access = PersonalAccessToken::findToken($token);
        $user = $access?->tokenable;

        return $user instanceof User ? $user : null;
    }

    private function balance(User $user): int
    {
        return (int) DB::table('users')->where('id', $user->getKey())->value('coin_balance');
    }

    private function nowMs(): int
    {
        return (int) round(microtime(true) * 1000);
    }
}
