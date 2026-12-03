<?php

namespace Modules\Games\Ports;

/**
 * PORT (games): today's three biggest game winners, as the rows the home top-avatars block shows.
 * A build without the games feature binds nothing and the block gets an empty list.
 */
interface GameTopGamers
{
    /** @return array<int, array<string, mixed>> */
    public function topGamers(): array;
}
