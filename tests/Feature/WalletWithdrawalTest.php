<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\WithdrawalRequest;
use App\Services\WalletService;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class WalletWithdrawalTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_client_can_request_withdrawal_and_admin_can_approve(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $wallets = app(WalletService::class);
        $wallets->topUp($client, 500, 'Test credit for withdrawal');

        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->postJson('/api/app/account/wallet/withdraw', [
                'amount' => 200,
                'destination_phone' => '01011112233',
            ])
            ->assertCreated()
            ->assertJsonPath('withdrawal.status', 'pending')
            ->assertJsonPath('withdrawal.amount', 200)
            ->assertJsonPath('wallet.available', 300);

        $request = WithdrawalRequest::query()->where('user_id', $client->id)->latest('id')->firstOrFail();
        $this->assertSame('pending', $request->status);
        $this->assertEquals(200.0, (float) $client->fresh()->wallet->pending);

        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $wallets->approveWithdrawal($request, $admin);

        $this->assertSame('paid', $request->fresh()->status);
        $this->assertEquals(300.0, (float) $client->fresh()->wallet->available);
        $this->assertEquals(0.0, (float) $client->fresh()->wallet->pending);
        $this->assertEquals(200.0, (float) $client->fresh()->wallet->lifetime_withdrawn);
    }

    public function test_vendor_withdrawal_reject_restores_available_balance(): void
    {
        $vendorUser = User::query()->where('email', 'vendor@lens.app')->firstOrFail();
        $wallets = app(WalletService::class);
        $wallets->topUp($vendorUser, 800, 'Vendor available balance');

        $request = $wallets->requestWithdrawal($vendorUser, 250, [
            'destination_phone' => '01022223344',
            'destination_label' => 'Vodafone Cash',
        ]);

        $this->assertEquals(550.0, (float) $vendorUser->fresh()->wallet->available);
        $this->assertGreaterThanOrEqual(250.0, (float) $vendorUser->fresh()->wallet->pending);

        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $wallets->rejectWithdrawal($request, 'Incomplete bank details', $admin);

        $this->assertSame('rejected', $request->fresh()->status);
        $this->assertEquals(800.0, (float) $vendorUser->fresh()->wallet->available);
        $this->assertEquals(0.0, (float) $vendorUser->fresh()->wallet->lifetime_withdrawn);
    }

    public function test_cannot_withdraw_more_than_available_or_stack_pending_requests(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        app(WalletService::class)->topUp($client, 100, 'Small balance');

        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->postJson('/api/app/account/wallet/withdraw', [
                'amount' => 150,
                'destination_phone' => '01011112233',
            ])
            ->assertStatus(422);

        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->postJson('/api/app/account/wallet/withdraw', [
                'amount' => 40,
                'destination_phone' => '01011112233',
            ])
            ->assertCreated();

        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->postJson('/api/app/account/wallet/withdraw', [
                'amount' => 20,
                'destination_phone' => '01011112233',
            ])
            ->assertStatus(422)
            ->assertJsonPath('errors.amount.0', 'You already have a pending withdrawal request.');
    }

    public function test_wallet_payload_includes_withdrawals(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        app(WalletService::class)->topUp($client, 120, 'Credit');
        app(WalletService::class)->requestWithdrawal($client, 50, [
            'destination_phone' => '01011112233',
        ]);

        $this->withHeaders(['X-Lens-Client' => 'client@lens.app'])
            ->getJson('/api/app/account/wallet')
            ->assertOk()
            ->assertJsonPath('wallet.open_withdrawal_total', 50)
            ->assertJsonPath('withdrawals.0.status', 'pending')
            ->assertJsonPath('default_destination_phone', $client->phone);
    }
}
