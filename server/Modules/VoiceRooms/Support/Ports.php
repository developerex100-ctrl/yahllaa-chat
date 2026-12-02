<?php

declare(strict_types=1);

namespace Modules\VoiceRooms\Support;

use Modules\VoiceRooms\Contracts\RoomBackgroundSource;
use Modules\VoiceRooms\Contracts\RoomBoxPresence;
use Modules\VoiceRooms\Contracts\RoomPks;
use Modules\VoiceRooms\Services\NullRoomBackgroundSource;
use Modules\VoiceRooms\Services\NullRoomPks;
use Modules\VoiceRooms\Support\NullPorts\NullRoomBoxPresence;

/**
 * The rooms' add-on ports, resolved the safe way.
 *
 * The lucky box, the PK of a live stream and the owner backgrounds are add-ons:
 * their ports are bound by this feature's provider and replaced by the add-on
 * once it is installed. On a deployment where that provider did not register
 * (a stale provider manifest, a container rebuilt from an older image) every
 * `app(Port::class)` call took the room list down with "Target [...] is not
 * instantiable". Asking through here returns the null port instead, so a room
 * list keeps working on a server that runs no add-on at all.
 */
final class Ports
{
    public static function boxPresence(): RoomBoxPresence
    {
        $port = RoomBoxPresence::class;

        return app()->bound($port) ? app($port) : new NullRoomBoxPresence();
    }

    public static function roomPks(): RoomPks
    {
        $port = RoomPks::class;

        return app()->bound($port) ? app($port) : new NullRoomPks();
    }

    public static function roomBackgroundSource(): RoomBackgroundSource
    {
        $port = RoomBackgroundSource::class;

        return app()->bound($port) ? app($port) : new NullRoomBackgroundSource();
    }
}
