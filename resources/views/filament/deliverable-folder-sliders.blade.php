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
            <div
                wire:ignore
                x-data="{ i: 0, n: {{ $slides->count() }} }"
                class="rounded-xl border border-gray-200 dark:border-white/10 overflow-hidden bg-gray-50 dark:bg-gray-950"
            >
                <div class="flex items-center gap-2 px-4 py-3 border-b border-gray-200 dark:border-white/10">
                    <span class="text-primary-600">📁</span>
                    <span class="font-semibold text-sm">{{ $folder }}</span>
                    <span class="ml-auto text-xs text-gray-500" x-text="(i + 1) + ' / ' + n"></span>
                </div>
                <div class="relative bg-black">
                    <div class="h-72 flex items-center justify-center">
                        @foreach($slides as $index => $file)
                            @php $url = $file->publicUrl(); @endphp
                            <div
                                x-show="i === {{ $index }}"
                                x-cloak
                                class="absolute inset-0 flex items-center justify-center p-3"
                            >
                                @if($url && $file->isImage())
                                    <a href="{{ $url }}" target="_blank" rel="noopener" class="max-h-full max-w-full">
                                        <img src="{{ $url }}" alt="{{ $file->original_name ?: basename($file->path) }}" class="max-h-64 max-w-full object-contain rounded-md">
                                    </a>
                                @elseif($url && $file->isVideo())
                                    <video src="{{ $url }}" controls class="max-h-64 max-w-full rounded-md"></video>
                                @elseif($url)
                                    <a href="{{ $url }}" target="_blank" rel="noopener" class="underline text-primary-400">
                                        {{ $file->original_name ?: basename($file->path) }}
                                    </a>
                                @else
                                    <span class="text-gray-400 text-sm">{{ $file->original_name ?: 'File' }}</span>
                                @endif
                            </div>
                        @endforeach
                    </div>
                    @if($slides->count() > 1)
                        <button
                            type="button"
                            class="absolute left-2 top-1/2 -translate-y-1/2 rounded-full bg-black/60 text-white w-8 h-8"
                            @click="i = (i + n - 1) % n"
                            aria-label="Previous"
                        >‹</button>
                        <button
                            type="button"
                            class="absolute right-2 top-1/2 -translate-y-1/2 rounded-full bg-black/60 text-white w-8 h-8"
                            @click="i = (i + 1) % n"
                            aria-label="Next"
                        >›</button>
                    @endif
                </div>
                <p class="px-4 py-2 text-xs text-gray-500 truncate" x-text="[
                    @foreach($slides as $file)
                        @json($file->original_name ?: basename((string) $file->path)),
                    @endforeach
                ][i] || ''"></p>
            </div>
        @endforeach
    </div>
@endif
