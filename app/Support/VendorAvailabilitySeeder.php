<?php

namespace App\Support;

use App\Models\Vendor;
use App\Models\VendorAvailability;
use Illuminate\Support\Facades\DB;

class VendorAvailabilitySeeder
{
    /**
     * Default open session starts (hour, minute, duration hours).
     *
     * @var list<array{0: int, 1: int, 2: int}>
     */
    public const DEFAULT_BLOCKS = [
        [10, 0, 2],
        [12, 0, 2],
        [14, 0, 2],
        [16, 0, 2],
        [18, 0, 2],
    ];

    /**
     * Ensure active vendors have open available times ahead.
     *
     * @return array{vendors: int, created: int, skipped: int}
     */
    public static function seedAll(int $days = 30, bool $onlyMissing = true): array
    {
        $created = 0;
        $skipped = 0;
        $vendors = 0;

        Vendor::query()
            ->where('is_active', true)
            ->orderBy('id')
            ->chunkById(50, function ($chunk) use ($days, $onlyMissing, &$created, &$skipped, &$vendors): void {
                foreach ($chunk as $vendor) {
                    $vendors++;
                    $result = self::seedVendor($vendor, $days, $onlyMissing);
                    $created += $result['created'];
                    $skipped += $result['skipped'];
                }
            });

        return compact('vendors', 'created', 'skipped');
    }

    /**
     * @return array{created: int, skipped: int}
     */
    public static function seedVendor(Vendor $vendor, int $days = 30, bool $onlyMissing = true): array
    {
        if ($onlyMissing) {
            $hasFutureOpen = $vendor->availabilities()
                ->where('status', 'open')
                ->where('starts_at', '>=', now())
                ->exists();
            if ($hasFutureOpen) {
                return ['created' => 0, 'skipped' => 1];
            }
        }

        $existing = VendorAvailability::query()
            ->where('vendor_id', $vendor->id)
            ->where('starts_at', '>=', now()->startOfDay())
            ->pluck('starts_at')
            ->map(fn ($value): string => $value->format('Y-m-d H:i:s'))
            ->flip()
            ->all();

        $rows = [];
        $skipped = 0;
        $startDay = now()->startOfDay();
        $now = now()->addHour();

        for ($day = 0; $day < $days; $day++) {
            $date = $startDay->copy()->addDays($day);
            foreach (self::DEFAULT_BLOCKS as [$hour, $minute, $durationHours]) {
                $starts = $date->copy()->setTime($hour, $minute);
                $ends = $starts->copy()->addHours($durationHours);
                $key = $starts->format('Y-m-d H:i:s');

                if ($starts->lessThanOrEqualTo($now) || isset($existing[$key])) {
                    $skipped++;

                    continue;
                }

                $rows[] = [
                    'vendor_id' => $vendor->id,
                    'starts_at' => $starts,
                    'ends_at' => $ends,
                    'status' => 'open',
                    'notes' => 'Open booking window',
                    'created_at' => now(),
                    'updated_at' => now(),
                ];
            }
        }

        foreach (array_chunk($rows, 200) as $chunk) {
            DB::table('vendor_availabilities')->insert($chunk);
        }

        return ['created' => count($rows), 'skipped' => $skipped];
    }
}
