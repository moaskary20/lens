@php
    $groups = \App\Models\Deliverable::folderGroups($booking ?? null);
@endphp

@if($groups->isEmpty())
    <p class="text-sm text-gray-500 dark:text-gray-400">No files uploaded</p>
@else
    <div class="space-y-6">
        @foreach($groups as $folder => $files)
            @php
                $slides = $files->values();
            @endphp
            <div class="lens-file-gallery rounded-xl border border-gray-200 dark:border-white/10 overflow-hidden bg-gray-50 dark:bg-gray-950">
                <div class="flex items-center gap-2 px-4 py-3 border-b border-gray-200 dark:border-white/10">
                    <span class="text-primary-600" aria-hidden="true">📁</span>
                    <span class="font-semibold text-sm">{{ $folder }}</span>
                    <span class="ml-auto text-xs text-gray-500">{{ $slides->count() }} {{ $slides->count() === 1 ? 'file' : 'files' }}</span>
                </div>
                <div class="lens-file-gallery__grid">
                    @foreach($slides as $file)
                        @php
                            $url = $file->previewUrl();
                            $name = $file->original_name ?: basename((string) $file->path);
                        @endphp
                        @if($url && $file->isImage())
                            <button
                                type="button"
                                class="lens-gallery-thumb"
                                data-lens-gallery-image="{{ $url }}"
                                aria-label="Open {{ $name }}"
                            >
                                <img src="{{ $url }}" alt="{{ $name }}">
                                <span>{{ $name }}</span>
                            </button>
                        @elseif($url && $file->isVideo())
                            <figure class="lens-file-gallery__video">
                                <video src="{{ $url }}#t=0.1" controls preload="metadata" playsinline></video>
                                <figcaption>{{ $name }}</figcaption>
                            </figure>
                        @elseif($url)
                            <a href="{{ $url }}" target="_blank" rel="noopener" class="lens-file-gallery__file">
                                <span>{{ $name }}</span>
                            </a>
                        @else
                            <div class="lens-file-gallery__file is-missing">
                                <span>{{ $name }}</span>
                            </div>
                        @endif
                    @endforeach
                </div>
            </div>
        @endforeach
    </div>
@endif
