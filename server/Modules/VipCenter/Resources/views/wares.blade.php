<div class="box box-solid">
    <div class="box-header with-border">
        <h3 class="box-title">Which ware each VIP level gets</h3>
    </div>
    <form method="post" action="{{ admin_url('vip-wares') }}">
        @csrf
        <div class="box-body">
            <p class="text-muted">
                Upload the file in the Store first (an entrance animation is a ware of type Entrance), then pick it here.
                One row per VIP level, so VIP 1 and VIP 7 can hand out different wares. The last row is the pick for every
                level that has no row of its own. A privilege left on none hands out nothing.
            </p>
            @if ($levels->isEmpty())
                <div class="alert alert-warning">
                    No VIP level yet. Create one first on <a href="{{ admin_url('vip-levels') }}">VIP Levels</a>.
                </div>
            @else
                <div class="table-responsive">
                    <table class="table table-bordered table-condensed">
                        <thead>
                            <tr>
                                <th style="min-width:120px">Level</th>
                                @foreach ($labels as $label)
                                    <th>{{ $label }}</th>
                                @endforeach
                            </tr>
                        </thead>
                        <tbody>
                            @foreach ($levels as $level)
                                <tr>
                                    <td><strong>VIP {{ $level->number }}</strong><br><small class="text-muted">{{ $level->name }}</small></td>
                                    @foreach ($labels as $kind => $label)
                                        <td style="min-width:170px">
                                            <select class="form-control input-sm" name="wares[{{ $level->id }}][{{ $kind }}]">
                                                <option value="0">— none —</option>
                                                @foreach ($choices[$kind] as $ware)
                                                    <option value="{{ $ware->id }}" @selected((int) ($picked[$level->id][$kind] ?? 0) === (int) $ware->id)>
                                                        #{{ $ware->id }} — {{ $ware->name ?: ($ware->title ?: 'ware') }}
                                                    </option>
                                                @endforeach
                                            </select>
                                        </td>
                                    @endforeach
                                </tr>
                            @endforeach
                            <tr class="active">
                                <td><strong>Every level</strong><br><small class="text-muted">fallback</small></td>
                                @foreach ($labels as $kind => $label)
                                    <td>
                                        <select class="form-control input-sm" name="wares[0][{{ $kind }}]">
                                            <option value="0">— none —</option>
                                            @foreach ($choices[$kind] as $ware)
                                                <option value="{{ $ware->id }}" @selected((int) ($picked[0][$kind] ?? 0) === (int) $ware->id)>
                                                    #{{ $ware->id }} — {{ $ware->name ?: ($ware->title ?: 'ware') }}
                                                </option>
                                            @endforeach
                                        </select>
                                    </td>
                                @endforeach
                            </tr>
                        </tbody>
                    </table>
                </div>
                <p class="help-block">
                    Empty column? The Store has no ware of that type yet. VIP icon reads wares of type VIP icon, avatar
                    frame reads Avatar frame, entrance reads Entrance, and so on.
                </p>
            @endif
        </div>
        <div class="box-footer">
            <button type="submit" class="btn btn-primary">Save</button>
        </div>
    </form>
</div>
