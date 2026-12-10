<div class="box box-solid">
    <div class="box-header with-border">
        <h3 class="box-title">Which ware a VIP gets</h3>
    </div>
    <form method="post" action="{{ admin_url('vip-wares') }}">
        @csrf
        <div class="box-body">
            <p class="text-muted">
                Upload the file in the Store first (an entrance animation is a ware of type Entrance), then pick it here.
                A privilege left on none hands out nothing.
            </p>
            @foreach ($labels as $kind => $label)
                <div class="form-group row">
                    <label class="col-sm-3 control-label">{{ $label }}</label>
                    <div class="col-sm-7">
                        <select class="form-control" name="wares[{{ $kind }}]">
                            <option value="0">— none —</option>
                            @foreach ($choices[$kind] as $ware)
                                <option value="{{ $ware->id }}" @selected((int) ($picked[$kind] ?? 0) === (int) $ware->id)>
                                    #{{ $ware->id }} — {{ $ware->name ?: ($ware->title ?: 'ware') }}
                                </option>
                            @endforeach
                        </select>
                        @if (empty($choices[$kind]))
                            <span class="help-block">No ware of this type in the Store yet.</span>
                        @endif
                    </div>
                </div>
            @endforeach
        </div>
        <div class="box-footer">
            <button type="submit" class="btn btn-primary">Save</button>
        </div>
    </form>
</div>
