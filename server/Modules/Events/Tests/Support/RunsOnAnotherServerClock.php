<?php

declare(strict_types=1);

namespace Modules\Events\Tests\Support;

use Carbon\Carbon;

/**
 * A server whose clock is not GMT (APP_TIMEZONE and the PHP default zone are one place on the map, 4 hours ahead or 5 behind) counts the same days and weeks as one
 * on GMT: the event week is Sunday 00:00 GMT to Saturday, whatever the wall clock of the server says. A test says which clock the server has and which instant it is,
 * and reads what the feature did. Dubai is ahead of GMT (a Saturday evening there is already Sunday morning), New York behind (a Sunday midnight GMT is still Saturday evening).
 */
trait RunsOnAnotherServerClock
{
    /** the two clocks every case runs on: one ahead of GMT, one behind it */
    private const SERVER_CLOCKS = ['Asia/Dubai', 'America/New_York'];

    private ?string $serverClockWas = null;

    private mixed $configClockWas = null;

    protected function serverClockIs(string $zone): void
    {
        if ($this->serverClockWas === null) {
            $this->serverClockWas = date_default_timezone_get();
            $this->configClockWas = config('app.timezone');
        }
        date_default_timezone_set($zone);
        config(['app.timezone' => $zone]);
    }

    /** the instant is given in GMT whatever clock the server has */
    protected function itIsGmt(string $dateTime): void
    {
        Carbon::setTestNow(Carbon::parse($dateTime, 'UTC'));
    }

    protected function restoreServerClock(): void
    {
        Carbon::setTestNow();
        if ($this->serverClockWas !== null) {
            date_default_timezone_set($this->serverClockWas);
            config(['app.timezone' => $this->configClockWas]);
            $this->serverClockWas = null;
        }
    }

    /** @return list<string> */
    protected function serverClocks(): array
    {
        return self::SERVER_CLOCKS;
    }
}
