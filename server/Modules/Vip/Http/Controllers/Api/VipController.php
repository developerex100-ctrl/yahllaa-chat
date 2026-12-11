<?php

namespace Modules\Vip\Http\Controllers\Api;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Vip\Models\VipGift;
use Modules\Vip\Services\VipService;

class VipController extends Controller
{
    private function ok($data = null, string $msg = 'ok'): JsonResponse
    {
        return response()->json(['status' => true, 'message' => $msg, 'data' => $data]);
    }

    private function fail(\Throwable $e): JsonResponse
    {
        $m = $e->getMessage();

        return response()->json(['status' => false, 'message' => str_starts_with($m, 'vip::') ? __($m) : __('vip::vip.failed'), 'data' => null], 422);
    }

    public function index(Request $r): JsonResponse
    {
        return $this->ok(VipService::page($r->user()));
    }

    public function buy(Request $r): JsonResponse
    {
        $d = $r->validate(['level' => 'required|integer|between:1,7']);
        try { VipService::purchase($r->user(), (int) $d['level']); } catch (\Throwable $e) { return $this->fail($e); }

        return $this->ok(VipService::page($r->user()), __('vip::vip.bought'));
    }

    public function gift(Request $r): JsonResponse
    {
        $d = $r->validate(['level' => 'required|integer|between:1,7', 'user_id' => 'required|integer|min:1']);
        try { VipService::purchase($r->user(), (int) $d['level'], (int) $d['user_id']); } catch (\Throwable $e) { return $this->fail($e); }

        return $this->ok(null, __('vip::vip.gifted'));
    }

    public function wear(Request $r): JsonResponse
    {
        $d = $r->validate(['level' => 'required|integer|between:1,7']);

        return VipService::wear($r->user(), (int) $d['level']) ? $this->ok(VipService::page($r->user())) : $this->fail(new \RuntimeException('vip::vip.not_owned'));
    }

    public function switch(Request $r): JsonResponse
    {
        $d = $r->validate(['kind' => 'required|integer', 'on' => 'required|boolean']);

        return VipService::setSwitch($r->user(), (int) $d['kind'], (bool) $d['on']) ? $this->ok() : $this->fail(new \RuntimeException('vip::vip.no_privilege'));
    }

    public function gifts(Request $r): JsonResponse
    {
        $id = $r->user()->id;

        return $this->ok(VipGift::where('sender_id', $id)->orWhere('receiver_id', $id)->latest()->limit(50)->get());
    }
}
