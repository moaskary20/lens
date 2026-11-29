<?php

namespace Tests\Feature;

use App\Models\Vendor;
use App\Support\VendorAppProfile;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class VendorEditReviewTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_vendor_edit_stays_marketplace_visible_and_discard_keeps_live_profile(): void
    {
        Storage::disk('public')->put('vendors/ids/fahad-nid.jpg', 'nid');
        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $vendor->forceFill(['national_id_image' => 'vendors/ids/fahad-nid.jpg'])->save();
        $this->assertSame('verified', $vendor->verification_status);

        $headers = ['X-Lens-Client' => 'vendor@lens.app', 'Accept' => 'application/json'];
        $payload = [
            'name' => 'Fahad Photography',
            'email' => 'vendor@lens.app',
            'phone' => '01022223344',
            'locale' => 'en',
            'city_id' => $vendor->city_id,
            'display_name' => 'Pending Name Only',
            'vendor_type' => 'photographer',
            'date_of_birth' => '1992-04-18',
            'profession' => 'Editorial photographer',
            'years_experience' => 7,
            'bio' => 'Updated bio for review.',
            'contact_email' => 'vendor@lens.app',
            'whatsapp' => '01022223344',
            'instagram' => 'https://instagram.com/fahadlight',
            'instagram_followers' => 1,
            'tiktok_url' => 'https://tiktok.com/@fahadlight',
            'tiktok_followers' => 1,
            'facebook_url' => 'https://facebook.com/fahadlight',
            'facebook_followers' => 1,
            'address' => 'Zamalek, Cairo',
            'latitude' => 30.0626,
            'longitude' => 31.2197,
            'half_day_price' => 2100,
            'full_day_price' => 3600,
            'payout_method' => 'bank',
            'bank_name' => $vendor->bank_name ?: 'CIB',
            'bank_account_holder' => $vendor->bank_account_holder ?: 'Fahad',
            'bank_account_number' => $vendor->bank_account_number ?: '123',
            'bank_account_type' => 'current',
        ];

        $this->withHeaders($headers)
            ->postJson('/api/app/account/profile', $payload)
            ->assertOk()
            ->assertJsonPath('verification_status', 'vendor_edit');

        $vendor->refresh();
        $this->assertSame('Fahad Studio Light', $vendor->display_name);
        $this->assertSame('vendor_edit', $vendor->verification_status);
        $this->assertTrue($vendor->isMarketplaceVisible());
        $this->getJson('/api/app/vendors/'.$vendor->id)
            ->assertOk()
            ->assertJsonPath('display_name', 'Fahad Studio Light');

        $diff = VendorAppProfile::pendingDiff($vendor);
        $this->assertNotEmpty($diff);
        $this->assertTrue(collect($diff)->contains(fn (array $row): bool => $row['label'] === 'Display name'));

        VendorAppProfile::discardPending($vendor->fresh());
        $vendor->refresh();
        $this->assertSame('verified', $vendor->verification_status);
        $this->assertSame('Fahad Studio Light', $vendor->display_name);
        $this->assertNull($vendor->pending_profile);
    }

    public function test_pending_registration_still_applies_live(): void
    {
        $pending = Vendor::query()->where('display_name', 'Noor Cyclorama')->firstOrFail();
        $this->assertSame('pending', $pending->verification_status);
        $this->assertFalse(VendorAppProfile::shouldStageEdits($pending));
    }
}
