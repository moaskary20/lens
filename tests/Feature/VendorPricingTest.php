<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\PricingModel;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorType;
use App\Services\BookingWorkflow;
use App\Support\Pricing;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class VendorPricingTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_default_models_match_vendor_types(): void
    {
        $this->assertTrue(PricingModel::query()->where('slug', 'half_full_day')->exists());
        $this->assertTrue(PricingModel::query()->where('slug', 'hourly')->exists());
        $this->assertTrue(PricingModel::query()->where('slug', 'per_video')->exists());
        $this->assertTrue(PricingModel::query()->where('slug', 'per_minute')->exists());

        $map = [
            'photographer' => 'half_full_day',
            'videographer' => 'half_full_day',
            'reels' => 'half_full_day',
            'studio' => 'hourly',
            'model' => 'half_full_day',
            'ugc' => 'per_video',
            'food_stylist' => 'half_full_day',
            'voice' => 'per_minute',
        ];

        foreach ($map as $slug => $model) {
            $type = VendorType::query()->where('slug', $slug)->with('pricingModel')->firstOrFail();
            $this->assertSame($model, $type->pricingModel?->slug);
        }
    }

    public function test_vendor_rate_fills_session_price_for_half_day(): void
    {
        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();

        $this->assertEquals(1800.0, Pricing::sessionAmount($vendor, 'half_day'));
        $this->assertEquals(3200.0, Pricing::sessionAmount($vendor, 'full_day'));
    }

    public function test_studio_hourly_multiplies_by_hours(): void
    {
        $vendor = Vendor::query()->where('display_name', 'Noor Cyclorama')->firstOrFail();

        $this->assertEquals(250.0, Pricing::sessionAmount($vendor, 'hourly', 1));
        $this->assertEquals(1000.0, Pricing::sessionAmount($vendor, 'hourly', 4));
    }

    public function test_vendor_can_accept_and_reject_pending_requests(): void
    {
        $booking = Booking::query()->where('reference', 'LN-1003')->firstOrFail();
        $this->assertSame('pending', $booking->status);

        app(BookingWorkflow::class)->accept($booking);
        $this->assertSame('accepted', $booking->fresh()->status);

        $other = Booking::query()->create([
            'reference' => 'LN-1004',
            'client_id' => $booking->client_id,
            'vendor_id' => $booking->vendor_id,
            'status' => 'pending',
            'session_price' => 1800,
            'escrow_status' => 'none',
            'payout_status' => 'none',
        ]);

        app(BookingWorkflow::class)->reject($other);
        $this->assertSame('rejected', $other->fresh()->status);
    }

    public function test_admin_can_create_a_custom_pricing_model(): void
    {
        $model = PricingModel::query()->create([
            'slug' => 'weekend_pack',
            'name_en' => 'Weekend package',
            'is_active' => true,
        ]);
        $model->fields()->create([
            'key' => 'custom',
            'storage_key' => 'weekend',
            'label' => 'Weekend 8 hours',
            'package_type' => 'weekend',
            'unit' => 'session',
            'duration_hours' => 8,
        ]);

        $type = VendorType::query()->where('slug', 'photographer')->firstOrFail();
        $type->update(['pricing_model_id' => $model->id]);

        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $vendor->update(['extras' => array_merge($vendor->extras ?? [], ['prices' => ['weekend' => 4500]])]);

        $this->assertEquals(4500.0, Pricing::sessionAmount($vendor->fresh(), 'weekend'));

        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $this->actingAs($admin)->get('/admin/pricing-models/'.$model->id.'/edit')->assertOk()->assertSee('Weekend 8 hours');
    }

    public function test_pricing_model_form_requires_a_vendor_type(): void
    {
        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();

        $this->actingAs($admin)
            ->get('/admin/pricing-models/create')
            ->assertOk()
            ->assertSee('Vendor type');
    }

    public function test_sync_vendor_pricing_aligns_vendors_to_models(): void
    {
        $studio = Vendor::query()->where('display_name', 'Noor Cyclorama')->firstOrFail();
        $studio->update([
            'half_day_price' => 999,
            'full_day_price' => 1999,
            'hourly_price' => null,
            'extras' => [],
        ]);

        $this->artisan('lens:sync-vendor-pricing')->assertSuccessful();

        $studio->refresh();
        $this->assertNull($studio->half_day_price);
        $this->assertNull($studio->full_day_price);
        $this->assertNotNull($studio->hourly_price);
        $this->assertGreaterThan(0, (float) $studio->hourly_price);
        $this->assertSame(
            (int) VendorType::query()->where('slug', 'studio')->value('pricing_model_id'),
            (int) data_get($studio->extras, 'pricing_model_id'),
        );
        $this->assertNotEmpty($studio->bookablePackages());
        $this->assertSame(['hourly'], collect($studio->bookablePackages())->pluck('key')->all());
    }

    public function test_sync_vendor_pricing_does_not_clear_type_expected_prices_when_model_mismatch(): void
    {
        $photographerType = VendorType::query()->where('slug', 'photographer')->firstOrFail();
        $halfFullModelId = (int) PricingModel::query()->where('slug', 'half_full_day')->value('id');

        $wrongModel = PricingModel::query()->create([
            'slug' => 'per_min_test',
            'name_en' => 'Per minute test',
            'is_active' => true,
            'sort_order' => 99,
        ]);
        $wrongModel->fields()->create([
            'key' => 'custom',
            'storage_key' => 'voice',
            'label' => 'Voice rate',
            'package_type' => 'per min',
            'unit' => 'minute',
            'duration_hours' => null,
            'helper_text' => 'Test-only custom field',
            'sort_order' => 0,
        ]);

        $photographerType->update(['pricing_model_id' => $wrongModel->id]);

        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $vendor->update([
            'half_day_price' => 2100,
            'full_day_price' => 3600,
            'hourly_price' => null,
        ]);

        $this->artisan('lens:sync-vendor-pricing')->assertSuccessful();

        $vendor->refresh();
        $photographerType->refresh();

        $this->assertEquals(2100.0, (float) $vendor->half_day_price);
        $this->assertEquals(3600.0, (float) $vendor->full_day_price);
        $this->assertNotEmpty($vendor->bookablePackages());
        $this->assertSame($halfFullModelId, (int) $photographerType->pricing_model_id);
    }

    public function test_voice_over_uses_per_minute_pricing_in_catalog_and_admin(): void
    {
        $catalog = collect(\App\Support\VendorRegisterCatalog::types())->keyBy('slug');
        $voice = $catalog->get('voice');

        $this->assertNotNull($voice);
        $this->assertSame('Per minute', $voice['pricing_model']);
        $this->assertSame('per_minute_price', $voice['pricing'][0]['key'] ?? null);
        $this->assertSame('Price per minute', $voice['pricing'][0]['label'] ?? null);
        $this->assertSame(
            ['per_minute', 'per_video'],
            collect($voice['pricing_models'] ?? [])->pluck('slug')->all(),
        );
        $this->assertSame(
            ['Per minute', 'Per video'],
            collect($voice['pricing_models'] ?? [])->pluck('name')->all(),
        );

        $vendor = Vendor::query()->where('display_name', 'Layla Voice')->firstOrFail();
        $this->assertEquals(300.0, Pricing::sessionAmount($vendor, 'per_minute'));
        $this->assertSame([
            [
                'key' => 'per_minute',
                'label' => 'Price per minute',
                'price' => 300.0,
                'duration_hours' => null,
            ],
        ], $vendor->bookablePackages());

        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $this->actingAs($admin)
            ->get('/admin/vendors/'.$vendor->id.'/edit')
            ->assertOk()
            ->assertSee('Pricing model')
            ->assertSee('Per minute')
            ->assertSee('Per video')
            ->assertSee('Price per minute');

        $perVideoModelId = (int) PricingModel::query()->where('slug', 'per_video')->value('id');
        $vendor->update([
            'per_video_price' => 900,
            'per_minute_price' => null,
            'extras' => array_merge($vendor->extras ?? [], ['pricing_model_id' => $perVideoModelId]),
        ]);
        $vendor->refresh();
        $this->assertSame('per_video', $vendor->resolvedPricingModel()?->slug);
        $this->assertEquals(900.0, Pricing::sessionAmount($vendor, 'per_video'));
        $this->assertSame([
            [
                'key' => 'per_video',
                'label' => 'Price per video',
                'price' => 900.0,
                'duration_hours' => null,
            ],
        ], $vendor->bookablePackages());

        $this->artisan('lens:sync-vendor-pricing')->assertSuccessful();
        $vendor->refresh();
        $this->assertSame($perVideoModelId, (int) data_get($vendor->extras, 'pricing_model_id'));
        $this->assertEquals(900.0, (float) $vendor->per_video_price);
        $this->assertNull($vendor->per_minute_price);

        $cityId = \App\Models\City::query()->value('id');
        $email = 'new.voiceover@lens.app';
        $code = (string) $this->postJson('/api/app/auth/register-email', ['email' => $email])
            ->assertOk()
            ->json('debug_code');
        $emailToken = (string) $this->postJson('/api/app/auth/register-email/verify', [
            'email' => $email,
            'code' => $code,
        ])->assertOk()->json('email_token');

        \Illuminate\Support\Facades\Storage::fake('public');

        $response = $this->post('/api/app/auth/register', [
            'name' => 'Salma Voice',
            'email' => $email,
            'email_token' => $emailToken,
            'phone' => '01099887766',
            'password' => 'Password1!',
            'role' => 'vendor',
            'vendor_type' => 'voice',
            'display_name' => 'Salma Voice',
            'date_of_birth' => '1995-05-01',
            'years_experience' => 4,
            'bio' => 'Arabic and English commercial voice over artist.',
            'whatsapp' => '01099887766',
            'instagram' => 'https://instagram.com/salmavoice',
            'address' => 'Maadi, Cairo',
            'city_id' => $cityId,
            'profile_photo' => \Illuminate\Http\UploadedFile::fake()->image('profile.jpg'),
            'national_id_image' => \Illuminate\Http\UploadedFile::fake()->image('nid.jpg'),
            'cover_image' => \Illuminate\Http\UploadedFile::fake()->image('cover.jpg'),
            'payout_method' => 'bank',
            'bank_name' => 'CIB',
            'bank_account_holder' => 'Salma Voice',
            'bank_account_number' => '1234567890',
            'per_minute_price' => 450,
            'pricing_model_id' => PricingModel::query()->where('slug', 'per_minute')->value('id'),
        ], ['Accept' => 'application/json']);

        $response->assertCreated();
        $created = Vendor::query()->where('display_name', 'Salma Voice')->firstOrFail();
        $this->assertEquals(450.0, (float) $created->per_minute_price);
        $this->assertEquals(450.0, Pricing::sessionAmount($created, 'per_minute'));
        $this->assertEquals(450.0, (float) (\App\Support\VendorAppProfile::present($created)['per_minute_price'] ?? 0));
    }
}
