<?php

namespace Tests\Feature;

use App\Models\City;
use App\Models\Portfolio;
use App\Models\User;
use App\Models\Vendor;
use App\Notifications\RegisterEmailCode;
use App\Support\LensNotifier;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AppAuthTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    protected function vendorRegisterPayload(array $overrides = []): array
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $email = $overrides['email'] ?? 'cairo.motion@lens.app';
        $token = array_key_exists('email_token', $overrides)
            ? $overrides['email_token']
            : $this->issueRegisterEmailToken((string) $email);

        return array_merge([
            'name' => 'Cairo Motion',
            'email' => $email,
            'email_token' => $token,
            'password' => 'Password1!',
            'role' => 'vendor',
            'phone' => '01112345678',
            'city_id' => $cairo->id,
            'vendor_type' => 'videographer',
            'display_name' => 'Cairo Motion',
            'date_of_birth' => '1994-06-12',
            'profession' => 'Videographer',
            'years_experience' => 6,
            'bio' => 'Commercial and wedding films.',
            'contact_email' => 'cairo.motion@lens.app',
            'whatsapp' => '01112345678',
            'instagram' => 'https://instagram.com/cairomotion',
            'instagram_followers' => 12000,
            'tiktok_url' => 'https://tiktok.com/@cairomotion',
            'tiktok_followers' => 8000,
            'facebook_url' => 'https://facebook.com/cairomotion',
            'facebook_followers' => 5000,
            'address' => 'Zamalek, Cairo',
            'latitude' => 30.0626,
            'longitude' => 31.2197,
            'payout_method' => 'wallet',
            'wallet_network_type' => 'telecom',
            'wallet_telecom' => 'vodafone',
            'wallet_phone' => '01112345678',
            'half_day_price' => 1800,
            'full_day_price' => 3200,
            'profile_photo' => UploadedFile::fake()->image('photo.jpg'),
            'national_id_image' => UploadedFile::fake()->image('nid.jpg'),
            'cover_image' => UploadedFile::fake()->image('cover.jpg'),
        ], $overrides);
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    protected function clientRegisterPayload(array $overrides = []): array
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();
        $email = $overrides['email'] ?? 'nour@lens.app';
        $issueToken = ! array_key_exists('email_token', $overrides);

        $payload = array_merge([
            'name' => 'Nour Adel',
            'email' => $email,
            'password' => 'Password1!',
            'role' => 'client',
            'gender' => 'female',
            'phone' => '01012345678',
            'city_id' => $cairo->id,
            'avatar' => UploadedFile::fake()->image('avatar.jpg'),
        ], $overrides);

        if ($issueToken) {
            $payload['email_token'] = $this->issueRegisterEmailToken((string) $payload['email']);
        }

        return $payload;
    }

    protected function issueRegisterEmailToken(string $email): string
    {
        $sent = $this->postJson('/api/app/auth/register-email', ['email' => $email])
            ->assertOk();
        $code = $sent->json('debug_code');
        $this->assertIsString($code);

        return (string) $this->postJson('/api/app/auth/register-email/verify', [
            'email' => $email,
            'code' => $code,
        ])->assertOk()->json('email_token');
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    protected function withVerifiedEmail(array $payload): array
    {
        $payload['email_token'] = $this->issueRegisterEmailToken((string) $payload['email']);

        return $payload;
    }

    public function test_client_and_vendor_can_sign_in_and_see_their_bookings(): void
    {
        $this->postJson('/api/app/auth/login', [
            'email' => 'client@lens.app',
            'password' => 'password',
        ])->assertOk()
            ->assertJsonPath('role', 'client')
            ->assertJsonPath('email', 'client@lens.app');

        $clientBookings = $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->getJson('/api/app/bookings')
            ->assertOk()
            ->assertJsonPath('role', 'client');
        $this->assertNotEmpty($clientBookings->json('bookings'));
        $this->assertEquals('Fahad Studio Light', $clientBookings->json('bookings.0.counterpart'));
        $this->assertSame('01022223344', $clientBookings->json('bookings.0.phone'));
        $this->assertSame('01022223344', $clientBookings->json('bookings.0.whatsapp'));
        $this->assertTrue($clientBookings->json('bookings.0.can_chat'));
        $this->assertNotEmpty($clientBookings->json('bookings.0.vendor_id'));
        $this->assertContains($clientBookings->json('bookings.0.group'), ['upcoming', 'completed', 'canceled']);
        $photo = (string) $clientBookings->json('bookings.0.photo');
        $this->assertNotEmpty($photo);
        $this->assertTrue(str_starts_with($photo, 'http://') || str_starts_with($photo, 'https://'));
        $profilePhoto = (string) $clientBookings->json('bookings.0.vendor.profile_photo_url');
        $this->assertNotEmpty($profilePhoto);
        $this->assertTrue(str_starts_with($profilePhoto, 'http://') || str_starts_with($profilePhoto, 'https://'));
        $cover = (string) $clientBookings->json('bookings.0.vendor.cover_url');
        $this->assertNotEmpty($cover);
        $this->assertTrue(str_starts_with($cover, 'http://') || str_starts_with($cover, 'https://'));
        $this->assertIsArray($clientBookings->json('summary'));
        $this->assertEquals(
            count($clientBookings->json('bookings')),
            (int) $clientBookings->json('summary.upcoming')
            + (int) $clientBookings->json('summary.completed')
            + (int) $clientBookings->json('summary.canceled'),
        );

        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $vendor->update(['contact_phone' => null, 'whatsapp' => null]);
        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->getJson('/api/app/bookings')
            ->assertOk()
            ->assertJsonPath('bookings.0.phone', '01022223344')
            ->assertJsonPath('bookings.0.whatsapp', '01022223344');

        $this->postJson('/api/app/auth/login', [
            'email' => 'vendor@lens.app',
            'password' => 'password',
        ])->assertOk()->assertJsonPath('role', 'vendor');

        $vendorBookings = $this->withHeaders(['X-Lens-Client' => 'vendor@lens.app'])
            ->getJson('/api/app/bookings')
            ->assertOk()
            ->assertJsonPath('role', 'vendor');
        $this->assertNotEmpty($vendorBookings->json('bookings'));
        $this->assertEquals('Sarah Bennett', $vendorBookings->json('bookings.0.counterpart'));
        $clientPhoto = (string) ($vendorBookings->json('bookings.0.photo')
            ?? $vendorBookings->json('bookings.0.client.avatar')
            ?? '');
        $this->assertNotEmpty($clientPhoto);
        $this->assertTrue(str_starts_with($clientPhoto, 'http://') || str_starts_with($clientPhoto, 'https://'));
    }

    public function test_guest_can_register_as_client_or_vendor(): void
    {
        Storage::fake('public');

        $this->post('/api/app/auth/register', $this->clientRegisterPayload([
            'name' => 'Nour Adel',
            'email' => 'nour@lens.app',
            'phone' => '01012345678',
        ]))->assertCreated()
            ->assertJsonPath('role', 'client')
            ->assertJsonPath('gender', 'female');

        $user = User::query()->where('email', 'nour@lens.app')->firstOrFail();
        $this->assertSame('client', $user->role);
        $this->assertSame('female', $user->gender);
        $this->assertNotEmpty($user->avatar);
        Storage::disk('public')->assertExists($user->avatar);

        $vendorPayload = $this->vendorRegisterPayload();
        unset($vendorPayload['latitude'], $vendorPayload['longitude']);

        $this->post('/api/app/auth/register', $vendorPayload)
            ->assertCreated()
            ->assertJsonPath('role', 'vendor');

        $user = User::query()->where('email', 'cairo.motion@lens.app')->firstOrFail();
        $this->assertNull($user->gender);
        $vendor = Vendor::query()->where('user_id', $user->id)->firstOrFail();
        $this->assertNull($vendor->latitude);
        $this->assertNull($vendor->longitude);
        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $registration = $admin->notifications()
            ->where('data->event', LensNotifier::ACCOUNT_REGISTERED)
            ->where('data->vendor_id', $vendor->id)
            ->firstOrFail();
        $this->assertSame(
            \App\Filament\Resources\VendorResource::getUrl('edit', ['record' => $vendor]),
            $registration->data['admin_url'] ?? null,
        );
    }

    public function test_register_stores_admin_profile_and_payout_fields(): void
    {
        Storage::fake('public');
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $this->post('/api/app/auth/register', $this->clientRegisterPayload([
            'name' => 'Mona Client',
            'email' => 'mona.client@lens.app',
            'phone' => '01599998877',
            'locale' => 'ar',
            'city_id' => $cairo->id,
        ]))->assertCreated()->assertJsonPath('role', 'client');

        $this->assertDatabaseHas('users', [
            'email' => 'mona.client@lens.app',
            'phone' => '01599998877',
            'locale' => 'ar',
            'city_id' => $cairo->id,
        ]);

        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'name' => 'Yasmin Lens',
            'email' => 'yasmin.vendor@lens.app',
            'phone' => '01588887766',
            'whatsapp' => '01588887766',
            'wallet_phone' => '01588887766',
            'vendor_type' => 'photographer',
            'display_name' => 'Yasmin Studio',
            'profession' => 'Wedding photographer',
            'years_experience' => 5,
            'contact_email' => 'yasmin.vendor@lens.app',
            'instagram' => 'https://instagram.com/yasminstudio',
            'instagram_followers' => 128000,
            'tiktok_url' => 'https://tiktok.com/@yasminstudio',
            'tiktok_followers' => 86000,
            'facebook_url' => 'https://facebook.com/yasminstudio',
            'facebook_followers' => 24000,
            'specialties' => ['wedding', 'editorial'],
            'filter_tags' => ['full-frame', 'portrait-lenses'],
            'extras' => [
                'cameras' => ['Sony A7 IV'],
                'lenses' => ['35mm f/1.4'],
            ],
            'projects' => [
                [
                    'type' => 'link',
                    'title' => 'Sahel campaign',
                    'completed_on' => '2025',
                    'external_url' => 'https://instagram.com/p/sahel',
                    'description' => 'Editorial portraits.',
                    'is_featured' => true,
                ],
            ],
        ]))->assertCreated()
            ->assertJsonPath('role', 'vendor')
            ->assertJsonPath('verification_status', 'pending');

        $vendor = Vendor::query()->where('display_name', 'Yasmin Studio')->firstOrFail();
        $this->assertSame('Wedding photographer', $vendor->profession);
        $this->assertSame(5, $vendor->years_experience);
        $this->assertNotEmpty($vendor->cover_image);
        $this->assertTrue(\Illuminate\Support\Facades\Storage::disk('public')->exists($vendor->cover_image));
        $this->assertNotEmpty(\App\Support\VendorAppProfile::publicUrl($vendor->cover_image));
        $this->assertSame('pending', $vendor->verification_status);
        $this->assertFalse($vendor->isMarketplaceVisible());

        // Client cannot self-verify through the register payload.
        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'email' => 'selfverify@lens.app',
            'phone' => '01511112222',
            'whatsapp' => '01511112222',
            'wallet_phone' => '01511112222',
            'display_name' => 'Self Verify Studio',
            'verification_status' => 'verified',
        ]))->assertCreated()->assertJsonPath('verification_status', 'pending');
        $this->assertSame('pending', Vendor::query()->where('display_name', 'Self Verify Studio')->value('verification_status'));
        $this->assertSame('wallet', $vendor->payout_method);
        $this->assertSame('vodafone', $vendor->wallet_telecom);
        $this->assertSame('01588887766', $vendor->wallet_phone);
        $this->assertSame('https://instagram.com/yasminstudio', $vendor->instagram);
        $this->assertSame(128000, $vendor->instagram_followers);
        $this->assertSame('https://tiktok.com/@yasminstudio', $vendor->tiktok_url);
        $this->assertSame(86000, $vendor->tiktok_followers);
        $this->assertSame('https://facebook.com/yasminstudio', $vendor->facebook_url);
        $this->assertSame(24000, $vendor->facebook_followers);
        $this->assertEqualsCanonicalizing(['wedding', 'editorial'], $vendor->specialties);
        $this->assertEqualsCanonicalizing(['full-frame', 'portrait-lenses'], $vendor->filterTags()->pluck('slug')->all());
        $this->assertSame(['Sony A7 IV'], $vendor->extras['cameras']);
        $this->assertEquals(1800.0, (float) $vendor->half_day_price);
        $this->assertTrue($vendor->portfolios()->where('title', 'Sahel campaign')->exists());
    }

    public function test_vendor_register_stores_a_photo_gallery(): void
    {
        Storage::fake('public');

        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'name' => 'Gallery Vendor',
            'email' => 'gallery.vendor@lens.app',
            'phone' => '01298765432',
            'whatsapp' => '01298765432',
            'wallet_phone' => '01298765432',
            'vendor_type' => 'photographer',
            'display_name' => 'Gallery Light',
            'contact_email' => 'gallery.vendor@lens.app',
            'half_day_price' => 1500,
            'full_day_price' => 2800,
            'projects' => [
                [
                    'type' => 'image',
                    'title' => 'Sahel gallery',
                    'files' => [
                        UploadedFile::fake()->image('one.jpg'),
                        UploadedFile::fake()->image('two.jpg'),
                    ],
                ],
            ],
        ]))->assertCreated();

        $vendor = Vendor::query()->where('display_name', 'Gallery Light')->firstOrFail();
        $this->assertSame(2, $vendor->portfolios()->count());
        $this->assertTrue($vendor->portfolios()->where('title', 'Sahel gallery')->where('type', 'image')->exists());
        foreach ($vendor->portfolios as $item) {
            $this->assertNotSame('', $item->path);
            Storage::disk('public')->assertExists($item->path);
        }
    }

    public function test_register_rejects_non_egyptian_mobile_numbers(): void
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $this->postJson('/api/app/auth/register', $this->withVerifiedEmail([
            'name' => 'Bad Phone',
            'email' => 'bad.phone@lens.app',
            'password' => 'Password1!',
            'role' => 'client',
            'gender' => 'female',
            'phone' => '01912345678',
            'city_id' => $cairo->id,
        ]))->assertStatus(422)->assertJsonValidationErrors('phone');

        $this->postJson('/api/app/auth/register', $this->withVerifiedEmail([
            'name' => 'Short Phone',
            'email' => 'short.phone@lens.app',
            'password' => 'Password1!',
            'role' => 'vendor',
            'phone' => '0101234567',
            'city_id' => $cairo->id,
            'vendor_type' => 'photographer',
        ]))->assertStatus(422)->assertJsonValidationErrors('phone');
    }

    public function test_register_rejects_duplicate_mobile_numbers(): void
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $this->post('/api/app/auth/register', $this->clientRegisterPayload([
            'name' => 'First Phone',
            'email' => 'first.phone@lens.app',
            'phone' => '01077776655',
        ]))->assertCreated();

        $this->postJson('/api/app/auth/register', $this->withVerifiedEmail([
            'name' => 'Second Phone',
            'email' => 'second.phone@lens.app',
            'password' => 'Password1!',
            'role' => 'client',
            'gender' => 'female',
            'phone' => '01077776655',
            'city_id' => $cairo->id,
        ]))->assertStatus(422)
            ->assertJsonValidationErrors('phone')
            ->assertJsonPath('errors.phone.0', 'This mobile number is already registered.');
    }

    public function test_staff_can_sign_in_on_the_app_as_a_client(): void
    {
        $this->postJson('/api/app/auth/login', [
            'email' => 'admin@lens.app',
            'password' => 'password',
        ])->assertOk()
            ->assertJsonPath('email', 'admin@lens.app')
            ->assertJsonPath('role', 'client');

        $this->withHeaders(['X-Lens-Client' => 'admin@lens.app'])
            ->getJson('/api/app/bookings')
            ->assertOk()
            ->assertJsonPath('role', 'client');
    }

    public function test_vendor_register_media_attaches_on_account_create(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $uploaded = $this->post('/api/app/auth/register-media', [
            'file' => UploadedFile::fake()->create('reel.mp4', 800, 'video/mp4'),
        ])->assertOk();

        $token = $uploaded->json('token');
        $this->assertIsString($token);
        $this->assertSame('video', $uploaded->json('kind'));

        $payload = $this->vendorRegisterPayload([
            'email' => 'video.signup@lens.app',
            'phone' => '01044443322',
            'whatsapp' => '01044443322',
            'wallet_phone' => '01044443322',
            'projects' => [[
                'type' => 'video',
                'title' => 'Wedding film',
                'uploads' => [$token],
            ]],
        ]);

        $this->post('/api/app/auth/register', $payload)
            ->assertCreated()
            ->assertJsonPath('role', 'vendor');

        $user = User::query()->where('email', 'video.signup@lens.app')->firstOrFail();
        $vendor = Vendor::query()->where('user_id', $user->id)->firstOrFail();
        $this->assertTrue(
            Portfolio::query()->where('vendor_id', $vendor->id)->where('type', 'video')->where('title', 'Wedding film')->exists()
        );
        $this->assertFalse(Storage::disk('local')->exists('register-tmp/'.$token.'/meta.json'));
    }

    public function test_register_requires_a_client_personal_photo(): void
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $this->postJson('/api/app/auth/register', $this->withVerifiedEmail([
            'name' => 'No Photo',
            'email' => 'nophoto@lens.app',
            'password' => 'Password1!',
            'role' => 'client',
            'gender' => 'female',
            'phone' => '01033334444',
            'city_id' => $cairo->id,
        ]))->assertStatus(422)
            ->assertJsonValidationErrors('avatar')
            ->assertJsonPath('errors.avatar.0', 'Add a personal photo.');
    }

    public function test_register_requires_gender(): void
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $this->postJson('/api/app/auth/register', $this->withVerifiedEmail([
            'name' => 'No Gender',
            'email' => 'nogender@lens.app',
            'password' => 'Password1!',
            'role' => 'client',
            'phone' => '01044445555',
            'city_id' => $cairo->id,
        ]))->assertStatus(422)->assertJsonValidationErrors('gender');
    }

    public function test_vendor_register_does_not_require_gender(): void
    {
        Storage::fake('public');

        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'email' => 'nogender.vendor@lens.app',
            'phone' => '01066667777',
            'whatsapp' => '01066667777',
            'wallet_phone' => '01066667777',
        ]))->assertCreated()
            ->assertJsonPath('role', 'vendor')
            ->assertJsonPath('gender', null);

        $this->assertNull(User::query()->where('email', 'nogender.vendor@lens.app')->value('gender'));
    }

    public function test_register_requires_a_verified_email_otp(): void
    {
        Notification::fake();
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();

        $this->postJson('/api/app/auth/register-email', [
            'email' => 'otp.client@lens.app',
        ])->assertOk();
        Notification::assertSentOnDemand(RegisterEmailCode::class);

        $this->postJson('/api/app/auth/register', [
            'name' => 'Otp Client',
            'email' => 'otp.client@lens.app',
            'password' => 'Password1!',
            'role' => 'client',
            'gender' => 'female',
            'phone' => '01022223333',
            'city_id' => $cairo->id,
        ])->assertStatus(422)->assertJsonValidationErrors('email_token');

        $this->postJson('/api/app/auth/register-email', [
            'email' => 'client@lens.app',
        ])->assertStatus(422)->assertJsonValidationErrors('email');
    }

    public function test_vendor_email_cannot_register_as_a_client(): void
    {
        $this->postJson('/api/app/auth/register-email', [
            'email' => 'vendor@lens.app',
            'role' => 'client',
            'gender' => 'female',
        ])->assertStatus(422)
            ->assertJsonValidationErrors('email')
            ->assertJsonPath('errors.email.0', 'This email is already registered as a vendor.');

        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();
        $this->withHeaders(['Accept' => 'application/json'])->post('/api/app/auth/register', [
            'name' => 'Dup Client',
            'email' => 'vendor@lens.app',
            'email_token' => 'x',
            'password' => 'Password1!',
            'role' => 'client',
            'gender' => 'female',
            'phone' => '01099998877',
            'city_id' => $cairo->id,
            'avatar' => UploadedFile::fake()->image('avatar.jpg'),
        ])->assertStatus(422)
            ->assertJsonValidationErrors('email')
            ->assertJsonPath('errors.email.0', 'This email is already registered as a vendor.');
    }

    public function test_client_email_cannot_register_as_a_vendor(): void
    {
        $this->postJson('/api/app/auth/register-email', [
            'email' => 'client@lens.app',
            'role' => 'vendor',
        ])->assertStatus(422)
            ->assertJsonValidationErrors('email')
            ->assertJsonPath('errors.email.0', 'This email is already registered as a client.');
    }

    public function test_deleted_client_can_register_again_with_same_email_and_phone(): void
    {
        $cairo = City::query()->where('name_en', 'Cairo')->firstOrFail();
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $email = $client->email;
        $phone = $client->phone;

        $client->delete();

        $this->assertDatabaseMissing('users', ['email' => $email]);
        $this->assertDatabaseMissing('register_email_otps', ['email' => $email]);

        $this->post('/api/app/auth/register', $this->clientRegisterPayload([
            'name' => 'Sarah Again',
            'email' => $email,
            'phone' => $phone,
            'city_id' => $cairo->id,
        ]))->assertCreated()->assertJsonPath('role', 'client');
    }

    public function test_deleted_vendor_can_register_again_with_same_email_and_phone(): void
    {
        Storage::fake('public');
        $user = User::query()->where('email', 'vendor@lens.app')->firstOrFail();
        $vendor = Vendor::query()->where('user_id', $user->id)->firstOrFail();
        $email = $user->email;
        $phone = $user->phone;
        $vendorId = $vendor->id;

        $vendor->delete();

        $this->assertDatabaseMissing('vendors', ['id' => $vendorId]);
        $this->assertDatabaseMissing('users', ['email' => $email]);
        $this->assertDatabaseMissing('register_email_otps', ['email' => $email]);

        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'email' => $email,
            'phone' => $phone,
            'whatsapp' => $phone,
        ]))->assertCreated()->assertJsonPath('role', 'vendor');
    }

    public function test_deleted_vendor_passes_early_email_and_phone_checks_and_reregisters_cleanly(): void
    {
        Storage::fake('public');
        Notification::fake();

        $email = 'rejoin.vendor@lens.app';
        $phone = '01088887766';

        // 1. Register a brand-new vendor through the full flow
        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'email' => $email,
            'phone' => $phone,
            'whatsapp' => $phone,
            'wallet_phone' => $phone,
        ]))->assertCreated()->assertJsonPath('role', 'vendor');

        // Confirm duplicate checks reject while active
        $this->postJson('/api/app/auth/register-email', [
            'email' => $email,
            'role' => 'vendor',
        ])->assertStatus(422)->assertJsonValidationErrors('email');

        $this->postJson('/api/app/auth/register-phone', [
            'phone' => $phone,
        ])->assertStatus(422)->assertJsonValidationErrors('phone');

        // 2. Delete the Vendor record (same path as Filament Admin Vendors -> Delete)
        $vendor = Vendor::query()->where('contact_email', $email)->firstOrFail();
        $vendor->delete();

        $this->assertDatabaseMissing('vendors', ['id' => $vendor->id]);
        $this->assertDatabaseMissing('users', ['email' => $email]);
        $this->assertDatabaseMissing('users', ['phone' => $phone]);
        $this->assertDatabaseMissing('register_email_otps', ['email' => $email]);

        // 3. Early checks & full re-registration with the exact same data succeed without errors
        $this->postJson('/api/app/auth/register-phone', [
            'phone' => $phone,
        ])->assertOk()->assertJsonPath('available', true);

        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'email' => $email,
            'phone' => $phone,
            'whatsapp' => $phone,
            'wallet_phone' => $phone,
        ]))->assertCreated()
            ->assertJsonPath('role', 'vendor')
            ->assertJsonPath('email', $email)
            ->assertJsonPath('phone', $phone);

        // 4. Delete from the mobile app (DELETE /api/app/account) and re-register again
        $this->withHeaders(['X-Lens-Client' => $email])
            ->deleteJson('/api/app/account')
            ->assertOk();

        $this->assertDatabaseMissing('users', ['email' => $email]);
        $this->assertDatabaseMissing('vendors', ['contact_email' => $email]);

        $this->postJson('/api/app/auth/register-phone', [
            'phone' => $phone,
        ])->assertOk()->assertJsonPath('available', true);

        $this->post('/api/app/auth/register', $this->vendorRegisterPayload([
            'email' => $email,
            'phone' => $phone,
            'whatsapp' => $phone,
            'wallet_phone' => $phone,
        ]))->assertCreated()->assertJsonPath('role', 'vendor');
    }

    public function test_register_phone_endpoint_detects_registered_and_invalid_numbers(): void
    {
        $existing = User::query()->where('email', 'client@lens.app')->firstOrFail();

        $this->postJson('/api/app/auth/register-phone', [
            'phone' => $existing->phone,
        ])->assertStatus(422)
            ->assertJsonValidationErrors('phone')
            ->assertJsonPath('errors.phone.0', 'This mobile number is already registered.');

        $this->postJson('/api/app/auth/register-phone', [
            'phone' => '+2'.$existing->phone,
        ])->assertStatus(422)
            ->assertJsonValidationErrors('phone')
            ->assertJsonPath('errors.phone.0', 'This mobile number is already registered.');

        $this->postJson('/api/app/auth/register-phone', [
            'phone' => '01912345678',
        ])->assertStatus(422)
            ->assertJsonValidationErrors('phone');

        $this->postJson('/api/app/auth/register-phone', [
            'phone' => '01098765432',
        ])->assertOk()
            ->assertJsonPath('available', true);
    }
}
