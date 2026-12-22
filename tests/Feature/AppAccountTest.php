<?php

namespace Tests\Feature;

use App\Filament\Resources\ClientResource\Pages\EditClient;
use App\Filament\Resources\ClientResource\Pages\ListClients;
use App\Models\City;
use App\Models\User;
use App\Models\UserAddress;
use App\Models\UserPaymentMethod;
use App\Models\Vendor;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;
use Tests\TestCase;

class AppAccountTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_client_saves_payment_method_address_and_admin_sees_them(): void
    {
        $headers = ['X-Lens-Client' => 'client@lens.app'];

        $this->withHeaders($headers)
            ->postJson('/api/app/account/payment-methods', [
                'type' => 'card',
                'is_default' => true,
                'details' => [
                    'card_holder' => 'Sarah Bennett',
                    'card_number' => '4242424242424242',
                    'card_expiry' => '12/28',
                    'cvv' => '123',
                ],
            ])
            ->assertCreated()
            ->assertJsonPath('type', 'card')
            ->assertJsonPath('details.card_last4', '4242')
            ->assertJsonMissingPath('details.card_number')
            ->assertJsonMissingPath('details.cvv');

        $this->withHeaders($headers)
            ->postJson('/api/app/account/addresses', [
                'label' => 'Home',
                'line' => 'Zamalek, Cairo',
                'city' => 'Cairo',
                'latitude' => 30.0626,
                'longitude' => 31.2197,
                'is_default' => true,
            ])
            ->assertCreated()
            ->assertJsonPath('line', 'Zamalek, Cairo');

        $this->withHeaders($headers)
            ->postJson('/api/app/account/settings', [
                'settings' => ['language' => 'en', 'chat_alerts' => false],
            ])
            ->assertOk()
            ->assertJsonPath('settings.chat_alerts', false);

        $this->assertTrue(UserPaymentMethod::query()->where('label', 'like', '%4242%')->exists());
        $this->assertTrue(UserAddress::query()->where('line', 'Zamalek, Cairo')->exists());

        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $this->actingAs(User::query()->where('email', 'admin@lens.app')->firstOrFail())
            ->get('/admin/clients/'.$client->id.'/edit')
            ->assertOk()
            ->assertSee('Payment methods')
            ->assertSee('Addresses')
            ->assertSee('App settings')
            ->assertSee('Push notifications')
            ->assertSee('Reduce motion');
    }

    public function test_admin_can_set_client_preferences_from_dropdowns(): void
    {
        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();

        $this->actingAs($admin);

        Livewire::test(EditClient::class, ['record' => $client->getRouteKey()])
            ->fillForm([
                'app_settings' => [
                    'push_notifications' => '0',
                    'email_offers' => '0',
                    'hide_activity' => '1',
                    'reduce_motion' => '1',
                    'language' => 'ar',
                ],
            ])
            ->call('save')
            ->assertHasNoFormErrors();

        $client->refresh();
        $this->assertFalse((bool) $client->app_settings['push_notifications']);
        $this->assertFalse((bool) $client->app_settings['email_offers']);
        $this->assertTrue((bool) $client->app_settings['hide_activity']);
        $this->assertTrue((bool) $client->app_settings['reduce_motion']);
        $this->assertSame('ar', $client->app_settings['language'] ?? null);
        $this->assertSame('ar', $client->locale);

        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->getJson('/api/app/account/settings')
            ->assertOk()
            ->assertJsonPath('settings.push_notifications', false)
            ->assertJsonPath('settings.email_offers', false)
            ->assertJsonPath('settings.hide_activity', true)
            ->assertJsonPath('settings.reduce_motion', true)
            ->assertJsonPath('settings.language', 'ar');
    }

    public function test_client_projects_include_current_bookings(): void
    {
        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();

        $projects = $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->getJson('/api/app/account/projects')
            ->assertOk()
            ->assertJsonStructure(['projects' => [['title', 'phone', 'whatsapp', 'vendor']]])
            ->json('projects');

        $this->assertTrue(collect($projects)->contains(fn ($item) => (int) ($item['vendor']['id'] ?? 0) === (int) $vendor->id));
    }

    public function test_client_updates_profile_and_admin_sees_it(): void
    {
        Storage::fake('public');
        $giza = City::query()->where('name_en', 'Giza')->firstOrFail();
        $headers = ['X-Lens-Client' => 'client@lens.app', 'Accept' => 'application/json'];

        $this->withHeaders($headers)
            ->getJson('/api/app/account/profile')
            ->assertOk()
            ->assertJsonPath('email', 'client@lens.app')
            ->assertJsonPath('phone', '01011112233')
            ->assertJsonPath('role_label', 'Client');

        $this->withHeaders($headers)
            ->post('/api/app/account/profile', [
                'name' => 'Nora Adel',
                'email' => 'client@lens.app',
                'phone' => '01511112233',
                'locale' => 'ar',
                'city_id' => $giza->id,
                'avatar' => UploadedFile::fake()->image('avatar.jpg'),
            ])
            ->assertOk()
            ->assertJsonPath('name', 'Nora Adel')
            ->assertJsonPath('phone', '01511112233')
            ->assertJsonPath('locale', 'ar')
            ->assertJsonPath('city', 'Giza');

        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $this->assertNotNull($client->avatar);
        Storage::disk('public')->assertExists($client->avatar);
        $this->assertSame('ar', $client->locale);
        $this->assertSame((int) $giza->id, (int) $client->city_id);
        $this->assertSame('ar', $client->app_settings['language'] ?? null);

        $this->actingAs(User::query()->where('email', 'admin@lens.app')->firstOrFail())
            ->get('/admin/clients/'.$client->id.'/edit')
            ->assertOk()
            ->assertSee('Nora Adel')
            ->assertSee('01511112233');

        Livewire::actingAs(User::query()->where('email', 'admin@lens.app')->firstOrFail())
            ->test(ListClients::class)
            ->assertSee(Storage::disk('public')->url($client->avatar), false);
    }

    public function test_client_needs_current_password_to_change_it(): void
    {
        Storage::fake('public');
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $headers = ['X-Lens-Client' => 'client@lens.app', 'Accept' => 'application/json'];
        $payload = [
            'name' => 'Sarah Bennett',
            'email' => 'client@lens.app',
            'phone' => '01011112233',
            'locale' => 'en',
            'city_id' => $client->city_id,
            'password' => 'Newpass1!',
            'current_password' => 'wrong-pass',
            'avatar' => UploadedFile::fake()->image('avatar.jpg'),
        ];

        $this->withHeaders($headers)
            ->post('/api/app/account/profile', $payload)
            ->assertUnprocessable();

        $payload['current_password'] = 'password';
        $this->withHeaders($headers)
            ->post('/api/app/account/profile', $payload)
            ->assertOk();

        $this->assertTrue(Hash::check('Newpass1!', User::query()->where('email', 'client@lens.app')->firstOrFail()->password));
    }

    public function test_vendor_updates_profile_and_admin_sees_it(): void
    {
        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $headers = ['X-Lens-Client' => 'vendor@lens.app', 'Accept' => 'application/json'];

        // Ensure identity media paths resolve for the profile API (same disk admin reads).
        Storage::disk('public')->put('vendors/ids/fahad-nid.jpg', 'nid');
        if (blank($vendor->national_id_image)) {
            $vendor->forceFill(['national_id_image' => 'vendors/ids/fahad-nid.jpg'])->save();
        } elseif (! Storage::disk('public')->exists(ltrim((string) $vendor->national_id_image, '/'))) {
            Storage::disk('public')->put(ltrim((string) $vendor->national_id_image, '/'), 'nid');
        }

        $profile = $this->withHeaders($headers)
            ->getJson('/api/app/account/profile')
            ->assertOk()
            ->assertJsonPath('role', 'vendor')
            ->assertJsonPath('vendor.display_name', 'Fahad Studio Light')
            ->assertJsonPath('vendor.vendor_type', 'photographer')
            ->assertJsonPath('vendor.payout_method', 'bank')
            ->json();
        $this->assertNotEmpty(data_get($profile, 'vendor.national_id_image'));
        $this->assertNotEmpty(data_get($profile, 'vendor.cover_image'));

        $vendorPayload = [
            'name' => 'Fahad Photography',
            'email' => 'vendor@lens.app',
            'phone' => '01022223344',
            'locale' => 'en',
            'city_id' => $vendor->city_id,
            'display_name' => 'Fahad Light Desk',
            'vendor_type' => 'photographer',
            'date_of_birth' => '1992-04-18',
            'profession' => 'Editorial photographer',
            'years_experience' => 7,
            'bio' => 'Product and wedding photography with portrait lenses and strobe lighting.',
            'contact_email' => 'vendor@lens.app',
            'whatsapp' => '01022223344',
            'instagram' => 'https://instagram.com/fahadlight',
            'instagram_followers' => 150000,
            'tiktok_url' => 'https://tiktok.com/@fahadlight',
            'tiktok_followers' => 90000,
            'facebook_url' => 'https://facebook.com/fahadlight',
            'facebook_followers' => 30000,
            'address' => 'Zamalek, Cairo',
            'latitude' => 30.0626,
            'longitude' => 31.2197,
            'half_day_price' => 2100,
            'full_day_price' => 3600,
            'payout_method' => 'paypal',
            'paypal_email' => 'fahad@paypal.com',
            'paypal_name' => 'Fahad',
            'specialties' => ['wedding', 'editorial'],
            'projects' => [
                [
                    'type' => 'link',
                    'title' => 'Gouna editorial',
                    'external_url' => 'https://instagram.com/p/gouna',
                    'description' => 'Summer lookbook.',
                    'is_featured' => true,
                ],
                [
                    'type' => 'audio',
                    'title' => 'Voice recording',
                    'description' => 'Narration sample.',
                    'is_featured' => false,
                ],
            ],
        ];

        $liveName = $vendor->display_name;

        $this->withHeaders($headers)
            ->postJson('/api/app/account/profile', $vendorPayload)
            ->assertOk()
            ->assertJsonPath('verification_status', 'vendor_edit')
            ->assertJsonPath('vendor.verification_status', 'vendor_edit')
            ->assertJsonPath('vendor.has_pending_edits', true)
            // Owner present() overlays pending draft.
            ->assertJsonPath('vendor.display_name', 'Fahad Light Desk')
            ->assertJsonPath('vendor.payout_method', 'paypal')
            ->assertJsonPath('vendor.half_day_price', 2100)
            ->assertJsonPath('vendor.address', 'Zamalek, Cairo')
            ->assertJsonPath('vendor.instagram', 'https://instagram.com/fahadlight')
            ->assertJsonPath('vendor.instagram_followers', 150000)
            ->assertJsonPath('vendor.tiktok_url', 'https://tiktok.com/@fahadlight')
            ->assertJsonPath('vendor.tiktok_followers', 90000)
            ->assertJsonPath('vendor.facebook_url', 'https://facebook.com/fahadlight')
            ->assertJsonPath('vendor.facebook_followers', 30000)
            ->assertJsonPath('vendor.latitude', 30.0626);

        $vendor->refresh();
        $this->assertSame('vendor_edit', $vendor->verification_status);
        $this->assertSame($liveName, $vendor->display_name);
        $this->assertNotSame('paypal', $vendor->payout_method);
        $this->assertSame('Fahad Light Desk', data_get($vendor->pending_profile, 'display_name'));
        $this->assertTrue($vendor->isMarketplaceVisible());
        $this->assertTrue($vendor->portfolios()->where('title', 'Gouna editorial')->doesntExist());

        Storage::fake('public');
        Storage::disk('public')->put('vendors/ids/fahad-nid.jpg', 'nid');
        $vendor->forceFill([
            'national_id_image' => 'vendors/ids/fahad-nid.jpg',
            'cover_image' => 'vendors/covers/fahad-cover.jpg',
            'profile_photo' => 'vendors/photos/fahad.jpg',
        ])->save();
        Storage::disk('public')->put('vendors/covers/fahad-cover.jpg', 'cover');
        Storage::disk('public')->put('vendors/photos/fahad.jpg', 'photo');

        $this->withHeaders($headers)
            ->post('/api/app/account/profile', array_merge($vendorPayload, [
                'cover_image' => UploadedFile::fake()->image('cover.jpg'),
                'national_id_image' => UploadedFile::fake()->image('nid.jpg'),
                'profile_photo' => UploadedFile::fake()->image('photo.jpg'),
                'projects' => [
                    $vendorPayload['projects'][0],
                    [
                        ...$vendorPayload['projects'][1],
                        'files' => [
                            UploadedFile::fake()->create('narration.mp3', 150, 'audio/mpeg'),
                        ],
                    ],
                ],
            ]))
            ->assertOk();

        $vendor->refresh();
        $this->assertSame('vendors/covers/fahad-cover.jpg', $vendor->cover_image);
        $this->assertNotEmpty(data_get($vendor->pending_profile, 'cover_image'));
        $this->assertTrue(Storage::disk('public')->exists(data_get($vendor->pending_profile, 'cover_image')));

        \App\Support\VendorAppProfile::publishPending($vendor->fresh());
        $vendor->refresh();
        $this->assertSame('verified', $vendor->verification_status);
        $this->assertSame('Fahad Light Desk', $vendor->display_name);
        $this->assertSame('paypal', $vendor->payout_method);
        $this->assertEquals(2100.0, (float) $vendor->half_day_price);
        $this->assertEqualsCanonicalizing(['wedding', 'editorial'], $vendor->specialties);
        $this->assertTrue($vendor->portfolios()->where('title', 'Gouna editorial')->exists());
        $voiceSample = $vendor->portfolios()->where('title', 'Voice recording')->first();
        $this->assertNotNull($voiceSample);
        $this->assertSame('audio', $voiceSample->type);
        $this->assertTrue(Storage::disk('public')->exists($voiceSample->path));
        $this->assertNull($vendor->pending_profile);
        $this->assertSame('Zamalek, Cairo', $vendor->address);
        $this->assertEquals(30.0626, (float) $vendor->latitude);
        $this->assertEquals(31.2197, (float) $vendor->longitude);
        $this->assertNotEmpty($vendor->cover_image);
        $this->assertNotEmpty($vendor->national_id_image);
        $this->assertNotEmpty($vendor->profile_photo);
        $this->assertTrue(Storage::disk('public')->exists($vendor->cover_image));
        $this->assertTrue(Storage::disk('public')->exists($vendor->national_id_image));
        $this->assertTrue(Storage::disk('public')->exists($vendor->profile_photo));
        $this->assertNotEmpty($vendor->user?->fresh()->avatar);
        $this->assertNotEmpty($vendor->user?->fresh()->avatarUrl());
        $this->assertNotEmpty(\App\Support\VendorAppProfile::publicUrl($vendor->cover_image));
        $this->assertNotEmpty(\App\Support\VendorAppProfile::publicUrl($vendor->national_id_image));

        // Admin empty FileUpload must not wipe app-stored National ID / Cover.
        $kept = \App\Support\VendorAppProfile::scrubIdentityMedia([
            'national_id_image' => '0',
            'cover_image' => false,
            'profile_photo' => null,
        ], $vendor->fresh());
        $this->assertArrayNotHasKey('national_id_image', $kept);
        $this->assertArrayNotHasKey('cover_image', $kept);

        // Broken leftovers ("0") must not count as stored media for app/admin.
        $vendor->forceFill(['cover_image' => '0', 'national_id_image' => '0'])->save();
        $this->assertFalse(\App\Support\VendorAppProfile::hasStoredMedia($vendor->fresh()->cover_image));
        $this->assertNull(\App\Support\VendorAppProfile::publicUrl($vendor->fresh()->cover_image));

        $this->actingAs(User::query()->where('email', 'admin@lens.app')->firstOrFail())
            ->get('/admin/vendors/'.$vendor->id.'/edit')
            ->assertOk()
            ->assertSee('Fahad Light Desk')
            ->assertSee('Identity')
            ->assertSee('Type profile')
            ->assertSee('Previous projects')
            ->assertSee('Bank & payouts')
            ->assertSee('Gouna editorial')
            ->assertSee('National ID card')
            ->assertSee('Cover image')
            ->assertSee('Zamalek, Cairo');

        // Social follower fields are admin-visible for bloggers/instructors only.
        $this->assertSame('https://instagram.com/fahadlight', $vendor->instagram);
        $this->assertSame(150000, (int) $vendor->instagram_followers);
    }

    public function test_logged_in_client_can_delete_account(): void
    {
        $email = 'client@lens.app';
        $this->assertDatabaseHas('users', ['email' => $email]);

        $this->withHeaders(['X-Lens-Client' => $email])
            ->deleteJson('/api/app/account')
            ->assertOk()
            ->assertJsonPath('ok', true);

        $this->assertDatabaseMissing('users', ['email' => $email]);
        $this->withHeaders(['X-Lens-Client' => $email])
            ->getJson('/api/app/account/profile')
            ->assertUnauthorized();
    }

    public function test_client_and_vendor_can_read_wallet_payload(): void
    {
        $client = $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->getJson('/api/app/account/wallet')
            ->assertOk()
            ->assertJsonPath('currency', 'EGP')
            ->assertJsonPath('role', 'client');
        $this->assertIsNumeric($client->json('wallet.available'));
        $this->assertIsArray($client->json('transactions'));

        $vendor = $this->withHeaders(['X-Lens-Client' => 'vendor@lens.app'])
            ->getJson('/api/app/account/wallet')
            ->assertOk()
            ->assertJsonPath('role', 'vendor');
        $this->assertArrayHasKey('lifetime_earned', $vendor->json('wallet'));
    }

}
