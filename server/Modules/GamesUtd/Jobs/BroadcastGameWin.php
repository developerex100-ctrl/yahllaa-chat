<?php

namespace Modules\GamesUtd\Jobs;

use App\Events\Ticker;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;

/** The big-win banner (`game.win.event`): published to the app-wide banner channel, off the wallet request. */
class BroadcastGameWin implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable;

    /** the keys of the banner the app draws: who (name, picture), how much, which game */
    private const SHOWN = ['message', 'event', 'uName', 'uImage', 'coins', 'gImage'];

    /** @param array<string, mixed> $banner */
    public function __construct(private array $banner)
    {
    }

    public function handle(): void
    {
        // the public channel carries what the banner draws and nothing else (no internal user id)
        $content = (array) ($this->banner['messageContent'] ?? []);
        event(new Ticker(['messageContent' => array_intersect_key($content, array_flip(self::SHOWN))]));
    }
}
