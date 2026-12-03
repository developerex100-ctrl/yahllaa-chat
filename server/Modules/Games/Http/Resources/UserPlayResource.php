<?php

namespace Modules\Games\Http\Resources;


use Illuminate\Http\Resources\Json\JsonResource;

class UserPlayResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @param  \Illuminate\Http\Request  $request
     * @return array|\Illuminate\Contracts\Support\Arrayable|\JsonSerializable
     */
    public function toArray($request)
    {

        $data = [
            'id' => @$this->id, // both

            'profile' => [
                'image' => \App\Support\Avatar::of($this) ?: '',
            ],
        ];
        return $data;
    }
}
