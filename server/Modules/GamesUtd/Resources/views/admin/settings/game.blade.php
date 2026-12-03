{{-- Settings > Games > the games provider of UTD Games, Quantum Nexus (its wallet callbacks are leader-cc-game/*), with its OWN app_key.
     The callback middleware accepts the active provider's key that matches the request signature. The switch saves the form when it changes. --}}
<x-panel.page-head :title="__('Games')" :description="__('Configure game providers and gaming settings')" />

<form action="{{ url('admin/game-provider-setting') }}" method="POST">
    @csrf
    <input type="hidden" name="redirect_to" value="{{ request()->fullUrl() }}">
    <input type="hidden" name="provider_code" value="utd">
    <input type="hidden" name="provider_name" value="UTD Game">
    <x-panel.card :title="__('UTD Game')" :subtitle="__('Game provider') . ' · Quantum Nexus'" icon="fas fa-dice">
        <x-slot:actions>
            <input type="hidden" name="active" value="0">
            <label class="pnl-switch"><input type="checkbox" id="utdRadio" name="active" value="1" data-autosubmit @checked($utdSettings['is_active'] ?? false)><i aria-hidden="true"></i></label>
        </x-slot:actions>

        <x-panel.field :label="__('app key (signature secret)')" for="app_key" :hint="__('The APP_KEY from UTD (Callback test step). Used for md5(orderedValues + APP_KEY) callback signatures.')">
            <x-panel.secret-input name="app_key" col="" :saved="($utdSettings['app_key_saved'] ?? false)" />
        </x-panel.field>

        {{-- The one value that is actually handed over. It is the BASE only, so pasting a full
             endpoint below into their wizard produces a doubled path. --}}
        <x-panel.copy-field :label="__('Give THIS to UTD')" id="utd_base_url" :value="rtrim(url('/'), '/')"
            :hint="__('Paste this one line into the Callback base URL field on the UTD project wizard. Nothing else from this page goes there.')" />

        <h4 class="pnl-subhead"><i class="fas fa-link" aria-hidden="true"></i> {{ __('Paths Quantum Nexus calls on this server (reference only)') }}</h4>
        @foreach ([
            'get_user_info'  => [__('Get user info'), url('api/leader-cc-game/get-user-info')],
            'change_balance' => [__('Change balance'), url('api/leader-cc-game/change-balance')],
            'make_up_orders' => [__('Make up orders'), url('api/leader-cc-game/make-up-orders')],
        ] as $key => [$endpointLabel, $endpointUrl])
            <x-panel.copy-field :label="$endpointLabel . ' · POST'" :id="'utd_ep_' . $key" :value="$endpointUrl" />
        @endforeach
        <small class="pnl-hint">{{ __('These are the games paths of this server, shown for reference. Only the base address above is handed over.') }}</small>
    </x-panel.card>
    <x-panel.save-bar attached :more="false" />
</form>
