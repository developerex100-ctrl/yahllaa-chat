<?php

namespace App\Http\Controllers\MiniGame;

use App\Exceptions\NotInfMoneyException;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\PersonalAccessToken;
use Modules\Wallet\Enum\UserCoinLogType;
use Modules\Wallet\Services\Ledger\CoinCredit;
use Modules\Wallet\Services\Ledger\CoinDebit;

/**
 * Game milik sendiri, tanpa penyedia UTD.
 *
 * Halaman game dibuka app lewat katalog All Games (tipe UTD Game) dengan URL
 * `?uid=&token=&lang=`. Token itu yang dipakai untuk mengenali pemain: saldo dibaca
 * dari users.coin_balance, taruhan dipotong lewat CoinDebit dan kemenangan dibayar
 * lewat CoinCredit, jadi semua uang lewat ledger yang sama dengan fitur lain.
 *
 * Satu taruhan = satu baris `mini_game_rounds` dengan `client_key` unik per pemain:
 * kiriman ulang (jaringan putus, tombol ditekan dua kali) menjawab ronde yang sudah
 * tersimpan dan tidak memotong koin dua kali. Undian memakai random_int (CSPRNG).
 */
class MiniGameController extends Controller
{
    /** Permainan yang dilayani: slug => aturan. */
    private const GAMES = [
        'dadu' => [
            'title' => 'Tebak Dadu',
            'min' => 100,
            'max' => 100000,
            'picks' => [1, 2, 3, 4, 5, 6],
            // satu angka dari enam, dibayar 5x taruhan (rumah menyisakan 1/6)
            'pay' => 5,
        ],
    ];

    /** Halaman game. Tanpa login di sini: token dibaca halaman dari URL. */
    public function page(string $slug)
    {
        $game = self::GAMES[$slug] ?? null;
        abort_if($game === null, 404);

        return response()
            ->view('mini-game.dadu', ['game' => $game, 'slug' => $slug])
            ->header('Cache-Control', 'no-store, max-age=0');
    }

    /** Saldo pemain, dipanggil halaman setelah dibuka. */
    public function me(Request $request, string $slug)
    {
        $user = $this->user($request);

        if ($user === null) {
            return $this->noSession();
        }

        return response()->json(['ok' => true, 'data' => [
            'name' => (string) $user->name,
            'balance' => $this->balance($user),
        ]]);
    }

    /** Satu ronde: potong taruhan, undi, bayar bila menang. */
    public function bet(Request $request, string $slug)
    {
        $user = $this->user($request);

        if ($user === null) {
            return $this->noSession();
        }

        $game = self::GAMES[$slug] ?? null;
        abort_if($game === null, 404);

        $data = $request->validate([
            'amount' => ['required', 'integer', 'min:'.$game['min'], 'max:'.$game['max']],
            'pick' => ['required', 'integer'],
            'key' => ['required', 'string', 'max:64'],
        ]);

        if (! in_array((int) $data['pick'], $game['picks'], true)) {
            return response()->json(['ok' => false, 'message' => 'Pilihan tidak dikenal.'], 422);
        }

        // kunci dari halaman: hanya huruf/angka/tanda aman, supaya bisa masuk ledger
        $key = (string) preg_replace('/[^A-Za-z0-9_.:-]/', '', (string) $data['key']);
        if ($key === '') {
            return response()->json(['ok' => false, 'message' => 'Kunci ronde tidak sah.'], 422);
        }

        $amount = (int) $data['amount'];

        $stored = $this->round($user, $key);
        if ($stored !== null) {
            return $this->answer($user, $stored, true);
        }

        $roll = random_int(min($game['picks']), max($game['picks']));
        $win = (int) $data['pick'] === $roll ? $amount * (int) $game['pay'] : 0;

        try {
            DB::transaction(function () use ($user, $slug, $game, $amount, $data, $roll, $win, $key) {
                CoinDebit::charge(
                    $user,
                    $amount,
                    UserCoinLogType::COIN_GAME,
                    'mg:'.$user->getKey().':'.$key,
                    $game['title'],
                );

                DB::table('mini_game_rounds')->insert([
                    'user_id' => $user->getKey(),
                    'game' => $slug,
                    'amount' => $amount,
                    'pick' => (int) $data['pick'],
                    'roll' => $roll,
                    'win' => $win,
                    'client_key' => $key,
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);

                if ($win > 0) {
                    CoinCredit::credit(
                        $user,
                        $win,
                        UserCoinLogType::COIN_GAME,
                        $game['title'],
                        'mg:'.$user->getKey().':'.$key.':win',
                    );
                }
            });
        } catch (NotInfMoneyException) {
            return response()->json(['ok' => false, 'message' => 'Koin tidak cukup.'], 402);
        } catch (UniqueConstraintViolationException $e) {
            // dua kiriman berbarengan dengan kunci yang sama: yang kedua menjawab ronde yang sudah ada
            $again = $this->round($user, $key);
            if ($again !== null) {
                return $this->answer($user, $again, true);
            }

            throw $e;
        }

        $round = $this->round($user, $key);
        if ($round === null) {
            return response()->json(['ok' => false, 'message' => 'Ronde gagal disimpan.'], 500);
        }

        return $this->answer($user, $round, false);
    }

    /** Pemain dari token yang dikirim app (Authorization: Bearer, atau ?token=). */
    private function user(Request $request): ?User
    {
        $token = (string) ($request->bearerToken() ?: $request->query('token', ''));

        if ($token === '') {
            return null;
        }

        $access = PersonalAccessToken::findToken($token);
        $user = $access?->tokenable;

        return $user instanceof User ? $user : null;
    }

    private function round(User $user, string $key): ?object
    {
        return DB::table('mini_game_rounds')
            ->where('user_id', $user->getKey())
            ->where('client_key', $key)
            ->first();
    }

    private function balance(User $user): int
    {
        return (int) DB::table('users')->where('id', $user->getKey())->value('coin_balance');
    }

    private function answer(User $user, object $round, bool $replay)
    {
        $win = (int) $round->win;
        $amount = (int) $round->amount;

        return response()->json(['ok' => true, 'data' => [
            'roll' => (int) $round->roll,
            'pick' => (int) $round->pick,
            'win' => $win,
            'net' => $win - $amount,
            'balance' => $this->balance($user),
            'replay' => $replay,
        ]]);
    }

    private function noSession()
    {
        return response()->json([
            'ok' => false,
            'message' => 'Sesi tidak valid. Buka game dari aplikasi.',
        ], 401);
    }
}
