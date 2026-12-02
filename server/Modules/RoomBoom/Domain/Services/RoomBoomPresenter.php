<?php

declare(strict_types=1);

namespace Modules\RoomBoom\Domain\Services;

use Illuminate\Database\Eloquent\Model;

/**
 * The room screen's side of the Room Boom add-on, which this server does not run.
 *
 * Modules\VoiceRooms\Http\Controllers\Api\V1\RoomListController type-hints this class
 * in its constructor, so the room list and the room screen could not be built on a
 * server that bought no add-on: every call ended in a 500. The real class ships with
 * the paid Room Boom feature; this stub answers the two questions the controller asks
 * with "no boom open" and "no achievements", which is exactly what a server without
 * the add-on has to say.
 *
 * It lives outside Modules/VoiceRooms on purpose: that folder is covered by its
 * signature.json, and one edited byte there makes the platform refuse the whole
 * feature. A folder without feature.json is not a feature, so this file is invisible
 * to the registry while the autoloader still finds the class.
 */
final class RoomBoomPresenter
{
    /** The boom open in a room: none, since the add-on is not installed. */
    public function openBoomForRoom(Model $room): mixed
    {
        return null;
    }

    /** The achievements the room owner has earned: none without the add-on. */
    public function achievementLevels(int|string|null $ownerId): array
    {
        return [];
    }
}
