<?php

namespace Tests\Feature;

use App\Models\City;
use App\Models\Vendor;
use App\Models\VendorType;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SeedSectionVendorsTest extends TestCase
{
    use RefreshDatabase;

    public function test_each_marketplace_type_gets_photo_vendors(): void
    {
        City::query()->create([
            'name_en' => 'Cairo',
            'name_ar' => 'القاهرة',
            'country' => 'EG',
            'is_active' => true,
        ]);
        VendorType::query()->create([
            'slug' => 'photographer',
            'name_en' => 'Photographers',
            'name_ar' => 'مصورون',
            'is_active' => true,
            'sort_order' => 1,
        ]);
        VendorType::query()->create([
            'slug' => 'ugc',
            'name_en' => 'UGC Creator',
            'name_ar' => 'صانع محتوى',
            'is_active' => true,
            'sort_order' => 2,
        ]);

        $this->artisan('lens:seed-section-vendors', ['--per-type' => 5])
            ->assertSuccessful();

        foreach (['photographer', 'ugc'] as $slug) {
            $type = VendorType::query()->where('slug', $slug)->firstOrFail();
            $count = Vendor::query()
                ->marketplaceVisible()
                ->where('vendor_type_id', $type->id)
                ->whereNotNull('profile_photo')
                ->whereNotNull('cover_image')
                ->count();
            $this->assertSame(5, $count, $slug.' should have 5 photo vendors');
            $vendor = Vendor::query()->where('vendor_type_id', $type->id)->first();
            $this->assertGreaterThan(0, $vendor->portfolios()->count());
        }
    }
}
