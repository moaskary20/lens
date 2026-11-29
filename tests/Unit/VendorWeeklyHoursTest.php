<?php

namespace Tests\Unit;

use App\Models\Vendor;
use App\Models\VendorAvailability;
use App\Support\VendorWeeklyHours;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class VendorWeeklyHoursTest extends TestCase
{
    use RefreshDatabase;

    public function test_expand_and_publish_creates_open_slots_for_open_days(): void
    {
        $this->seed();

        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $days = VendorWeeklyHours::defaults();
        foreach ($days as $index => $day) {
            $days[$index]['open'] = in_array($day['weekday'], [1, 3], true); // Mon + Wed
            $days[$index]['windows'] = [['start' => '09:00', 'end' => '13:00']];
        }

        VendorWeeklyHours::publish($vendor, $days, weeksAhead: 2);
        $vendor->refresh()->load('availabilities');

        $open = $vendor->availabilities()->where('status', 'open')->get();
        $this->assertSame(4, $open->count()); // 2 days × 2 weeks
        $this->assertTrue($open->every(fn (VendorAvailability $slot): bool => $slot->starts_at->format('H:i') === '09:00'));
        $this->assertTrue($open->every(fn (VendorAvailability $slot): bool => $slot->ends_at->format('H:i') === '13:00'));

        $hydrated = VendorWeeklyHours::hydrate($vendor);
        $this->assertTrue($hydrated[1]['open']); // Monday
        $this->assertTrue($hydrated[3]['open']); // Wednesday
        $this->assertFalse($hydrated[0]['open']); // Sunday
        $this->assertSame('09:00', $hydrated[1]['windows'][0]['start']);
        $this->assertSame('13:00', $hydrated[1]['windows'][0]['end']);
    }

    public function test_multiple_windows_per_day_expand_to_separate_slots(): void
    {
        $this->seed();

        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $days = VendorWeeklyHours::defaults();
        foreach ($days as $index => $day) {
            $days[$index]['open'] = $day['weekday'] === 1; // Monday only
            $days[$index]['windows'] = [
                ['start' => '09:00', 'end' => '12:00'],
                ['start' => '14:00', 'end' => '17:00'],
            ];
        }

        VendorWeeklyHours::publish($vendor, $days, weeksAhead: 1);
        $open = $vendor->fresh()->availabilities()->where('status', 'open')->orderBy('starts_at')->get();

        $this->assertSame(2, $open->count());
        $this->assertSame('09:00', $open[0]->starts_at->format('H:i'));
        $this->assertSame('12:00', $open[0]->ends_at->format('H:i'));
        $this->assertSame('14:00', $open[1]->starts_at->format('H:i'));
        $this->assertSame('17:00', $open[1]->ends_at->format('H:i'));

        $hydrated = VendorWeeklyHours::hydrate($vendor->fresh(['availabilities']));
        $this->assertCount(2, $hydrated[1]['windows']);
    }
}
