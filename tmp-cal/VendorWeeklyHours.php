<?php

namespace App\Support;

use App\Models\Vendor;
use App\Models\VendorAvailability;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class VendorWeeklyHours
{
    public const WEEKS_AHEAD = 4;

    /**
     * @return array<string, string>
     */
    public static function timeOptions(): array
    {
        $options = [];
        for ($hour = 6; $hour <= 23; $hour++) {
            foreach ([0, 30] as $minute) {
                if ($hour === 23 && $minute === 30) {
                    continue;
                }
                $value = sprintf('%02d:%02d', $hour, $minute);
                $options[$value] = self::formatAmPm($hour, $minute);
            }
        }

        return $options;
    }

    public static function formatAmPm(int $hour, int $minute): string
    {
        $meridiem = $hour >= 12 ? 'PM' : 'AM';
        $hour12 = $hour % 12 === 0 ? 12 : $hour % 12;

        return sprintf('%d:%02d %s', $hour12, $minute, $meridiem);
    }

    public static function formatAmPmValue(string $value): string
    {
        $parts = explode(':', $value);
        $hour = (int) ($parts[0] ?? 0);
        $minute = (int) ($parts[1] ?? 0);

        return self::formatAmPm($hour, $minute);
    }

    /**
     * @return list<array{weekday:int,label:string,open:bool,windows:list<array{start:string,end:string}>}>
     */
    public static function defaults(): array
    {
        $window = static fn (): array => [['start' => '10:00', 'end' => '18:00']];

        return [
            ['weekday' => 0, 'label' => 'Sunday', 'open' => true, 'windows' => $window()],
            ['weekday' => 1, 'label' => 'Monday', 'open' => true, 'windows' => $window()],
            ['weekday' => 2, 'label' => 'Tuesday', 'open' => true, 'windows' => $window()],
            ['weekday' => 3, 'label' => 'Wednesday', 'open' => true, 'windows' => $window()],
            ['weekday' => 4, 'label' => 'Thursday', 'open' => true, 'windows' => $window()],
            ['weekday' => 5, 'label' => 'Friday', 'open' => false, 'windows' => $window()],
            ['weekday' => 6, 'label' => 'Saturday', 'open' => true, 'windows' => $window()],
        ];
    }

    /**
     * Normalize legacy start/end days into windows[].
     *
     * @param  list<array<string, mixed>>  $days
     * @return list<array{weekday:int,label:string,open:bool,windows:list<array{start:string,end:string}>}>
     */
    public static function normalizeDays(array $days): array
    {
        $out = [];
        foreach ($days as $day) {
            $windows = [];
            if (is_array($day['windows'] ?? null)) {
                foreach ($day['windows'] as $window) {
                    if (! is_array($window)) {
                        continue;
                    }
                    $start = (string) ($window['start'] ?? '');
                    $end = (string) ($window['end'] ?? '');
                    if ($start === '' && $end === '') {
                        continue;
                    }
                    $windows[] = ['start' => $start ?: '10:00', 'end' => $end ?: '18:00'];
                }
            }
            if ($windows === [] && (isset($day['start']) || isset($day['end']))) {
                $windows[] = [
                    'start' => (string) ($day['start'] ?? '10:00'),
                    'end' => (string) ($day['end'] ?? '18:00'),
                ];
            }
            if ($windows === []) {
                $windows[] = ['start' => '10:00', 'end' => '18:00'];
            }

            // Sort + drop exact duplicates.
            usort($windows, fn (array $a, array $b): int => self::minutes($a['start']) <=> self::minutes($b['start']));
            $unique = [];
            $seen = [];
            foreach ($windows as $window) {
                $key = $window['start'].'-'.$window['end'];
                if (isset($seen[$key])) {
                    continue;
                }
                $seen[$key] = true;
                $unique[] = $window;
            }

            $out[] = [
                'weekday' => (int) ($day['weekday'] ?? 0),
                'label' => (string) ($day['label'] ?? ''),
                'open' => (bool) ($day['open'] ?? false),
                'windows' => array_values($unique),
            ];
        }

        return $out;
    }

    /**
     * Same hydration rules as the mobile Edit Profile calendar.
     *
     * @return list<array{weekday:int,label:string,open:bool,windows:list<array{start:string,end:string}>}>
     */
    public static function hydrate(Vendor $vendor): array
    {
        $days = self::defaults();
        $byWeekday = [];
        foreach ($days as $index => $day) {
            $byWeekday[$day['weekday']] = $index;
            $days[$index]['open'] = false;
            $days[$index]['windows'] = [];
        }

        $vendor->loadMissing('availabilities');
        foreach ($vendor->availabilities as $slot) {
            if (! $slot instanceof VendorAvailability) {
                continue;
            }
            if ($slot->status === 'blocked' || $slot->status === 'booked') {
                continue;
            }
            $start = $slot->starts_at?->copy()->timezone(config('app.timezone'));
            $end = $slot->ends_at?->copy()->timezone(config('app.timezone'));
            if (! $start || ! $end) {
                continue;
            }
            // Carbon: Sunday=0 … Saturday=6 (same as JS / mobile).
            $weekday = (int) $start->dayOfWeek;
            if (! array_key_exists($weekday, $byWeekday)) {
                continue;
            }
            $index = $byWeekday[$weekday];
            $days[$index]['open'] = true;
            $window = [
                'start' => $start->format('H:i'),
                'end' => $end->format('H:i'),
            ];
            $key = $window['start'].'-'.$window['end'];
            $existingKeys = array_map(
                fn (array $w): string => ($w['start'] ?? '').'-'.($w['end'] ?? ''),
                $days[$index]['windows'],
            );
            if (! in_array($key, $existingKeys, true)) {
                $days[$index]['windows'][] = $window;
            }
        }

        foreach ($days as $index => $day) {
            if ($day['windows'] === []) {
                $days[$index]['windows'] = [['start' => '10:00', 'end' => '18:00']];
            } else {
                usort($days[$index]['windows'], fn (array $a, array $b): int => self::minutes($a['start']) <=> self::minutes($b['start']));
            }
        }

        return $days;
    }

    /**
     * Expand weekly windows into concrete slots for the next N weeks (plus keep booked).
     *
     * @param  list<array<string, mixed>>  $days
     * @return list<array{id?:int,starts_at:string,ends_at:string,status:string,notes?:string|null}>
     */
    public static function expandSlots(Vendor $vendor, array $days, int $weeksAhead = self::WEEKS_AHEAD): array
    {
        $days = self::normalizeDays($days);
        self::assertDays($days);

        $out = [];
        foreach ($vendor->availabilities()->where('status', 'booked')->get() as $booked) {
            $out[] = [
                'id' => $booked->id,
                'starts_at' => $booked->starts_at?->toIso8601String(),
                'ends_at' => $booked->ends_at?->toIso8601String(),
                'status' => 'booked',
                'notes' => $booked->notes,
            ];
        }

        $today = Carbon::now(config('app.timezone'))->startOfDay();
        for ($week = 0; $week < $weeksAhead; $week++) {
            foreach ($days as $day) {
                if (! (bool) ($day['open'] ?? false)) {
                    continue;
                }
                $weekday = (int) ($day['weekday'] ?? -1);
                $delta = ($weekday - $today->dayOfWeek + 7) % 7;
                $date = $today->copy()->addDays($delta + ($week * 7));
                foreach ($day['windows'] as $window) {
                    $startParts = explode(':', (string) ($window['start'] ?? '10:00'));
                    $endParts = explode(':', (string) ($window['end'] ?? '18:00'));
                    $startsAt = $date->copy()->setTime((int) ($startParts[0] ?? 10), (int) ($startParts[1] ?? 0));
                    $endsAt = $date->copy()->setTime((int) ($endParts[0] ?? 18), (int) ($endParts[1] ?? 0));
                    if ($endsAt <= $startsAt) {
                        continue;
                    }
                    $out[] = [
                        'starts_at' => $startsAt->toIso8601String(),
                        'ends_at' => $endsAt->toIso8601String(),
                        'status' => 'open',
                    ];
                }
            }
        }

        return $out;
    }

    /**
     * @param  list<array<string, mixed>>  $days
     */
    public static function publish(Vendor $vendor, array $days, int $weeksAhead = self::WEEKS_AHEAD): void
    {
        $slots = self::expandSlots($vendor, $days, $weeksAhead);
        DB::transaction(function () use ($vendor, $slots): void {
            VendorAppProfile::syncAvailabilities($vendor, $slots);
        });
    }

    /**
     * @param  list<array<string, mixed>>  $days
     */
    public static function assertDays(array $days): void
    {
        $days = self::normalizeDays($days);
        foreach ($days as $index => $day) {
            if (! (bool) ($day['open'] ?? false)) {
                continue;
            }
            $label = (string) ($day['label'] ?? ('Day '.($index + 1)));
            $windows = $day['windows'] ?? [];
            if ($windows === []) {
                throw ValidationException::withMessages([
                    "weekDays.$index.windows" => $label.': add at least one From → To window.',
                ]);
            }
            foreach ($windows as $wIndex => $window) {
                $start = (string) ($window['start'] ?? '');
                $end = (string) ($window['end'] ?? '');
                if ($start === '' || $end === '') {
                    throw ValidationException::withMessages([
                        "weekDays.$index.windows.$wIndex.start" => $label.': choose From and To times.',
                    ]);
                }
                if (self::minutes($end) <= self::minutes($start)) {
                    throw ValidationException::withMessages([
                        "weekDays.$index.windows.$wIndex.end" => $label.': end time must be after start time.',
                    ]);
                }
            }
            // Detect overlapping windows on the same day.
            $sorted = $windows;
            usort($sorted, fn (array $a, array $b): int => self::minutes((string) $a['start']) <=> self::minutes((string) $b['start']));
            $prevEnd = null;
            foreach ($sorted as $window) {
                $startM = self::minutes((string) $window['start']);
                $endM = self::minutes((string) $window['end']);
                if ($prevEnd !== null && $startM < $prevEnd) {
                    throw ValidationException::withMessages([
                        "weekDays.$index.windows" => $label.': time windows cannot overlap.',
                    ]);
                }
                $prevEnd = $endM;
            }
        }
    }

    public static function minutes(string $value): int
    {
        $parts = explode(':', $value);
        $hour = (int) ($parts[0] ?? 0);
        $minute = (int) ($parts[1] ?? 0);

        return ($hour * 60) + $minute;
    }
}
