@extends('site.layout', ['title' => 'Deliverables', 'active' => 'bookings'])

@section('content')
<section class="book-flow wrap" data-reveal>
    <div class="page-head">
        <h1>Deliverables</h1>
        <p class="lede">{{ $booking->project_name }} · {{ $booking->reference }}</p>
        @if(!empty($downloads_unlocked) && !empty($deliverables))
            <a class="ai-btn" href="{{ route('site.bookings.deliverables.downloadAll', $booking) }}" style="margin-top:12px">Download all files</a>
        @endif
    </div>

    <div class="inbox-list">
        @php
            $grouped = collect($deliverables ?? [])->groupBy(fn ($file) => is_array($file) ? trim((string) ($file['folder'] ?? '')) : '');
        @endphp
        @forelse($grouped as $folder => $files)
            @if($folder !== '')
                <p class="lede" style="margin:16px 0 8px;font-weight:700">📁 {{ $folder }}</p>
            @endif
            @foreach($files as $file)
            @php
                $name = is_array($file) ? ($file['name'] ?? 'File') : 'File';
                $kind = is_array($file) ? ($file['kind'] ?? '') : '';
                $url = is_array($file) ? ($file['url'] ?? null) : null;
            @endphp
            <div class="inbox-item" style="flex-wrap:wrap;gap:12px">
                <div style="flex:1 1 180px">
                    <strong>{{ $name }}</strong>
                    <p class="lede" style="margin:4px 0 0">v{{ is_array($file) ? ($file['version'] ?? 1) : 1 }}</p>
                    @if($kind === 'video' && $url)
                        <div style="position:relative;margin-top:10px;background:#111;border-radius:12px;overflow:hidden">
                            <video src="{{ $url }}" controls playsinline preload="metadata" style="display:block;width:100%;max-height:240px;background:#000"></video>
                        </div>
                    @elseif($kind === 'image' && $url)
                        <img src="{{ $url }}" alt="{{ $name }}" style="margin-top:10px;max-height:180px;max-width:100%;border-radius:12px;object-fit:cover">
                    @endif
                </div>
                @if(!empty($downloads_unlocked) && is_array($file) && !empty($file['id']))
                    <a class="ghost-btn" href="{{ route('site.bookings.deliverables.download', [$booking, $file['id']]) }}" style="margin:0">Download</a>
                @endif
            </div>
            @endforeach
        @empty
            <div class="bookings-empty"><strong>No files yet</strong><p>Deliverables appear when the creator uploads them.</p></div>
        @endforelse
    </div>

    @if(($authUser->isVendor() ?? false) && (int) ($authUser->vendor?->id) === (int) $booking->vendor_id)
        <div class="site-shell-card delivery-drop" style="margin-top:18px">
            <h3 style="margin-top:0">Upload delivery</h3>
            <form method="post" action="{{ route('site.bookings.deliver', $booking) }}" enctype="multipart/form-data" class="site-shell-form">
                @csrf
                <label>Folder name (optional)
                    <input type="text" name="folder" maxlength="80" placeholder="e.g. Edited photos">
                </label>
                <input type="file" name="files[]" multiple required>
                <button class="ai-btn" type="submit">Upload</button>
            </form>
        </div>
    @else
        <div class="site-shell-card" style="margin-top:18px">
            <div class="cta-row" style="margin:0 0 14px">
                @if(in_array($booking->status, ['delivered', 'in_revision', 'checked_in'], true))
                    <form method="post" action="{{ route('site.bookings.approve', $booking) }}" onsubmit="return confirm('Approve this delivery and release funds to the creator?');">
                        @csrf
                        <button class="ai-btn" type="submit">Approve delivery</button>
                    </form>
                @endif
                @if(in_array($booking->status, ['delivered', 'in_revision'], true))
                <form method="post" action="{{ route('site.bookings.requestEdit', $booking) }}">
                    @csrf
                    <input type="hidden" name="change" value="Please revise the delivered files.">
                    <button class="ghost-btn" type="submit" style="margin:0">Request edit</button>
                </form>
                @endif
            </div>
            @if(in_array($booking->status, ['delivered', 'in_revision'], true))
            <form method="post" action="{{ route('site.bookings.refuse', $booking) }}" class="site-shell-form">
                @csrf
                <label for="refuse-reason">Refuse delivery</label>
                <textarea id="refuse-reason" name="reason" rows="3" required maxlength="2000" placeholder="Why are you refusing this delivery?"></textarea>
                <button class="ghost-btn" type="submit" style="margin:0;color:#ff3b30;border-color:#ff3b30">Refuse delivery</button>
            </form>
            @endif
        </div>
    @endif
</section>
@endsection
