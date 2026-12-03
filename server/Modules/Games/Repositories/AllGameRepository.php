<?php

namespace Modules\Games\Repositories;

use Modules\Games\Entities\AllGame;

class AllGameRepository
{
    public function getAllEnabledGames()
    {
        return AllGame::query()
            ->where(fn($q) => $q->where('url', '!=', null)->where('url', '!=', ''))
            ->where('is_enable', true)
            ->get();
    }

    public function findGameById($gameId)
    {
        return AllGame::find($gameId);
    }
}
