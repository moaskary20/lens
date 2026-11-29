<div class="space-y-4 rounded-xl border border-gray-200 bg-white p-4 shadow-sm dark:border-gray-700 dark:bg-gray-900">
    <div class="space-y-1">
        <h3 class="text-base font-semibold text-gray-950 dark:text-white">Weekly hours</h3>
        <p class="text-sm text-gray-500 dark:text-gray-400">
            Same calendar as the app: open each weekday and add one or more From → To windows. Clients can book inside these windows for the next {{ $weeksAhead }} weeks.
        </p>
        <p class="text-sm font-medium text-gray-700 dark:text-gray-300">
            {{ $this->openCount }} open day{{ $this->openCount === 1 ? '' : 's' }} · publishes {{ $weeksAhead }} weeks ahead
        </p>
    </div>

    <div class="space-y-3">
        @foreach ($weekDays as $index => $day)
            <div @class([
                'rounded-xl border p-4 transition',
                'border-orange-400/70 bg-orange-50/40 dark:border-orange-500/50 dark:bg-orange-500/5' => $day['open'],
                'border-gray-200 bg-gray-50 dark:border-gray-700 dark:bg-gray-800/60' => ! $day['open'],
            ])>
                <div class="flex flex-wrap items-center justify-between gap-3">
                    <div>
                        <div class="text-base font-semibold text-gray-950 dark:text-white">{{ $day['label'] }}</div>
                        <div @class([
                            'text-sm font-medium',
                            'text-emerald-600 dark:text-emerald-400' => $day['open'],
                            'text-gray-500 dark:text-gray-400' => ! $day['open'],
                        ])>
                            {{ $day['open'] ? 'Open for booking' : 'Closed' }}
                        </div>
                    </div>
                    <button
                        type="button"
                        wire:click="toggleDay({{ $index }})"
                        @class([
                            'inline-flex items-center rounded-full px-4 py-2 text-sm font-semibold transition',
                            'border border-orange-500 bg-white text-orange-600 dark:bg-gray-900 dark:text-orange-400' => $day['open'],
                            'bg-orange-500 text-white hover:bg-orange-600' => ! $day['open'],
                        ])
                    >
                        {{ $day['open'] ? 'Close day' : 'Open day' }}
                    </button>
                </div>

                @if ($day['open'])
                    <div class="mt-4 space-y-3">
                        <div class="text-sm font-medium text-gray-600 dark:text-gray-300">Available times</div>
                        @foreach (($day['windows'] ?? []) as $wIndex => $window)
                            <div class="grid grid-cols-1 gap-3 sm:grid-cols-[1fr_auto_1fr_auto] sm:items-end">
                                <div>
                                    <label class="mb-1 block text-xs text-gray-500">From</label>
                                    <select
                                        wire:model.live="weekDays.{{ $index }}.windows.{{ $wIndex }}.start"
                                        class="fi-input block w-full rounded-lg border-gray-300 text-sm shadow-sm focus:border-orange-500 focus:ring-orange-500 dark:border-gray-600 dark:bg-gray-900 dark:text-white"
                                    >
                                        @foreach ($this->timeOptions as $value => $label)
                                            <option value="{{ $value }}">{{ $label }}</option>
                                        @endforeach
                                    </select>
                                </div>
                                <div class="hidden pb-2 text-center text-gray-400 sm:block">→</div>
                                <div>
                                    <label class="mb-1 block text-xs text-gray-500">To</label>
                                    <select
                                        wire:model.live="weekDays.{{ $index }}.windows.{{ $wIndex }}.end"
                                        class="fi-input block w-full rounded-lg border-gray-300 text-sm shadow-sm focus:border-orange-500 focus:ring-orange-500 dark:border-gray-600 dark:bg-gray-900 dark:text-white"
                                    >
                                        @foreach ($this->timeOptions as $value => $label)
                                            <option value="{{ $value }}">{{ $label }}</option>
                                        @endforeach
                                    </select>
                                </div>
                                <button
                                    type="button"
                                    wire:click="removeWindow({{ $index }}, {{ $wIndex }})"
                                    @disabled(count($day['windows'] ?? []) <= 1)
                                    class="inline-flex items-center justify-center rounded-lg border border-gray-300 px-3 py-2 text-sm text-gray-600 disabled:opacity-40 dark:border-gray-600 dark:text-gray-300"
                                >
                                    Remove
                                </button>
                            </div>
                        @endforeach
                        <button
                            type="button"
                            wire:click="addWindow({{ $index }})"
                            class="inline-flex items-center rounded-full border border-orange-500 px-4 py-2 text-sm font-semibold text-orange-600 dark:text-orange-400"
                        >
                            Add From → To
                        </button>
                    </div>
                @endif
            </div>
        @endforeach
    </div>

    <div class="flex flex-wrap items-center justify-between gap-3 border-t border-gray-200 pt-4 dark:border-gray-700">
        <p class="text-xs text-gray-500 dark:text-gray-400">
            Booked slots stay locked and are kept with your weekly hours.
        </p>
        <x-filament::button wire:click="publish" color="warning" icon="heroicon-o-calendar-days">
            Save weekly hours
        </x-filament::button>
    </div>
</div>
