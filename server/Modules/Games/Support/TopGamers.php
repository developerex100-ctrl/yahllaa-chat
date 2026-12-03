<?php

namespace Modules\Games\Support;

use Modules\Games\Ports\GameTopGamers;
use Modules\Games\Repositories\CoinGameUserRepository;

/** Today's three biggest winners, in the row shape of the home top-avatars block (no coins: the block is cached for everyone). */
final class TopGamers implements GameTopGamers
{
    public function topGamers(): array
    {
        return app(CoinGameUserRepository::class)->topThree()->map(fn ($row) => [
            'id' => $row->id,
            'user' => [
                'id' => $row->user?->id ?? 0,
                'uid' => $row->user?->uid ?? 0,
                'name' => $row->user?->name ?? '',
                'image' => \App\Support\Avatar::of($row->user) ?? '',
            ],
        ])->all();
    }
}
