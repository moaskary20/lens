<?php

namespace Tests\Feature;

use App\Models\Vendor;
use App\Models\VendorAvailability;
use App\Support\VendorAvailabilitySeeder;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SeedVendorAvailabilityTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_every_active_vendor_gets_future_open_slots(): void
    {
        // Clear seeded windows so we can verify the seeder fills everyone.
        VendorAvailability::query()->where('status', 'open')->delete();

        $result = VendorAvailabilitySeeder::seedAll(days: 14, onlyMissing: true);

        $this->assertGreaterThan(0, $result['vendors']);
        $this->assertGreaterThan(0, $result['created']);

        $missing = Vendor::query()
            ->where('is_active', true)
            ->whereDoesntHave('availabilities', function ($query): void {
                $query->where('status', 'open')->where('starts_at', '>=', now());
            })
            ->count();

        $this->assertSame(0, $missing);

        $vendor = Vendor::query()->where('is_active', true)->firstOrFail();
        $this->getJson('/api/app/vendors/'.$vendor->id.'/availability')
            ->assertOk()
            ->assertJsonStructure(['availabilities' => [['id', 'starts_at', 'ends_at', 'status']]]);
    }
}
