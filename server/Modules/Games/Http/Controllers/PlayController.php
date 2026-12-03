<?php

namespace Modules\Games\Http\Controllers;

use App\Helpers\Common;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Modules\Games\Http\Resources\UserPlayResource;

/**
 * Who is playing: the two small reads/writes of the games tab.
 */
class PlayController extends Controller
{
    /** GET users/play: the online users who are in a game now */
    public function players()
    {
        $data = User::whereNotNull('game_id')->with(['profile:id,user_id,avatar'])->where('online', 1)->with('nowGame')->paginate(10);

        return Common::apiResponse(true, 'done', UserPlayResource::collection($data));
    }

    /** GET users/stop-play: the user leaves the game he was in */
    public function stopPlay(Request $request)
    {
        User::findOrFail($request->user()->id)->update(['game_id' => null]);

        return Common::apiResponse(true, 'done', [], 200);
    }
}
