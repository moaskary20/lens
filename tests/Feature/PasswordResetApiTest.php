<?php

namespace Tests\Feature;

use App\Models\User;
use App\Notifications\PasswordResetCode;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class PasswordResetApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_forgot_password_sends_code_for_known_email(): void
    {
        Notification::fake();

        $response = $this->postJson('/api/app/auth/forgot-password', [
            'email' => 'client@lens.app',
        ])->assertOk()
            ->assertJsonPath('sent', true);

        $this->assertNotEmpty($response->json('debug_code'));

        Notification::assertSentTo(
            User::query()->where('email', 'client@lens.app')->firstOrFail(),
            PasswordResetCode::class,
        );

        $this->assertDatabaseHas('password_reset_tokens', [
            'email' => 'client@lens.app',
        ]);
    }

    public function test_forgot_password_hides_unknown_emails(): void
    {
        Notification::fake();

        $this->postJson('/api/app/auth/forgot-password', [
            'email' => 'missing@lens.app',
        ])
            ->assertOk()
            ->assertJsonPath('sent', true);

        Notification::assertNothingSent();
    }

    public function test_reset_password_updates_login_credentials(): void
    {
        Notification::fake();

        $code = $this->postJson('/api/app/auth/forgot-password', [
            'email' => 'client@lens.app',
        ])->json('debug_code');

        $this->postJson('/api/app/auth/reset-password', [
            'email' => 'client@lens.app',
            'code' => $code,
            'password' => 'NewPass1!',
            'password_confirmation' => 'NewPass1!',
        ])
            ->assertOk()
            ->assertJsonPath('reset', true);

        $user = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $this->assertTrue(Hash::check('NewPass1!', $user->password));
        $this->assertDatabaseMissing('password_reset_tokens', ['email' => 'client@lens.app']);

        $this->postJson('/api/app/auth/login', [
            'email' => 'client@lens.app',
            'password' => 'NewPass1!',
        ])->assertOk();
    }

    public function test_reset_password_rejects_bad_code(): void
    {
        DB::table('password_reset_tokens')->updateOrInsert(
            ['email' => 'client@lens.app'],
            ['token' => Hash::make('123456'), 'created_at' => now()],
        );

        $this->postJson('/api/app/auth/reset-password', [
            'email' => 'client@lens.app',
            'code' => '000000',
            'password' => 'NewPass1!',
            'password_confirmation' => 'NewPass1!',
        ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['code']);
    }
}
