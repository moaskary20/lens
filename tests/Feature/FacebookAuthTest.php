<?php

namespace Tests\Feature;

use App\Models\User;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class FacebookAuthTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
        config([
            'services.facebook.app_id' => '1234567890',
            'services.facebook.app_secret' => 'test-secret',
        ]);
    }

    public function test_facebook_sign_in_creates_client(): void
    {
        Http::fake([
            'graph.facebook.com/me*' => Http::response([
                'id' => 'fb-user-100',
                'email' => 'new.facebook@lens.app',
                'name' => 'Facebook Client',
            ], 200),
            'graph.facebook.com/debug_token*' => Http::response([
                'data' => [
                    'is_valid' => true,
                    'app_id' => '1234567890',
                    'user_id' => 'fb-user-100',
                ],
            ], 200),
        ]);

        $this->postJson('/api/app/auth/facebook', [
            'access_token' => 'fake-facebook-token',
            'role' => 'client',
        ])
            ->assertOk()
            ->assertJsonPath('email', 'new.facebook@lens.app')
            ->assertJsonPath('role', 'client')
            ->assertJsonPath('name', 'Facebook Client');

        $user = User::query()->where('email', 'new.facebook@lens.app')->firstOrFail();
        $this->assertSame('fb-user-100', $user->facebook_id);
    }

    public function test_facebook_sign_in_links_existing_email(): void
    {
        Http::fake([
            'graph.facebook.com/me*' => Http::response([
                'id' => 'fb-user-client',
                'email' => 'client@lens.app',
                'name' => 'Lens Client',
            ], 200),
            'graph.facebook.com/debug_token*' => Http::response([
                'data' => [
                    'is_valid' => true,
                    'app_id' => '1234567890',
                ],
            ], 200),
        ]);

        $this->postJson('/api/app/auth/facebook', [
            'access_token' => 'fake-facebook-token-2',
        ])
            ->assertOk()
            ->assertJsonPath('email', 'client@lens.app');

        $existing = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $this->assertSame('fb-user-client', $existing->facebook_id);
    }

    public function test_facebook_sign_in_requires_email(): void
    {
        Http::fake([
            'graph.facebook.com/me*' => Http::response([
                'id' => 'fb-user-no-email',
                'name' => 'No Email',
            ], 200),
            'graph.facebook.com/debug_token*' => Http::response([
                'data' => ['is_valid' => true, 'app_id' => '1234567890'],
            ], 200),
        ]);

        $this->postJson('/api/app/auth/facebook', [
            'access_token' => 'fake-facebook-token-3',
        ])->assertStatus(422);
    }
}
