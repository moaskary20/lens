<?php

namespace Tests\Feature;

use App\Filament\Pages\NotificationSettings;
use App\Filament\Resources\NotificationResource\Pages\ListNotifications;
use App\Models\Booking;
use App\Models\Coupon;
use App\Models\Message;
use App\Models\Setting;
use App\Models\User;
use App\Models\Vendor;
use App\Notifications\LensAlert;
use App\Services\BookingWorkflow;
use App\Services\CancellationService;
use App\Services\DeliveryService;
use App\Services\EscrowService;
use App\Services\ReviewService;
use App\Services\WalletService;
use App\Support\LensNotifier;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Livewire\Livewire;
use Tests\TestCase;

class NotificationFlowTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
        $this->actingAs(User::query()->where('email', 'admin@lens.app')->firstOrFail());
    }

    public function test_admin_pages_and_vendor_bell_render(): void
    {
        $this->get('/admin/notification-settings')
            ->assertOk()
            ->assertSee('New account')
            ->assertSee('Request accepted')
            ->assertSee('Money transfers')
            ->assertSee('Send notification emails')
            ->assertSee('Email new messages')
            ->assertSee('Include message preview');

        $this->get('/admin/notification-log')->assertOk();
    }

    public function test_notification_log_shows_and_searches_by_user_phone(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $client->update(['phone' => '01012345678']);
        $notification = $client->notifications()->create([
            'id' => (string) Str::uuid(),
            'type' => 'test',
            'data' => ['title' => 'Phone search test'],
        ]);
        $otherClient = User::factory()->create(['phone' => '01187654321']);
        $otherNotification = $otherClient->notifications()->create([
            'id' => (string) Str::uuid(),
            'type' => 'test',
            'data' => ['title' => 'Other phone notification'],
        ]);

        $this->actingAs(User::query()->where('email', 'admin@lens.app')->firstOrFail());

        Livewire::test(ListNotifications::class)
            ->assertSee('01012345678')
            ->set('tableSearch', '01012345678')
            ->assertCanSeeTableRecords([$notification])
            ->assertCanNotSeeTableRecords([$otherNotification]);
    }

    public function test_registration_and_verification_notify_staff_and_vendor(): void
    {
        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $before = $admin->notifications()->count();

        $user = User::query()->create([
            'name' => 'New vendor',
            'email' => 'notify-vendor@lens.app',
            'password' => 'password',
            'role' => 'vendor',
            'is_active' => true,
        ]);
        $vendor = Vendor::query()->create([
            'user_id' => $user->id,
            'vendor_type_id' => Vendor::query()->firstOrFail()->vendor_type_id,
            'display_name' => 'Notify Studio',
            'verification_status' => 'pending',
            'is_active' => true,
        ]);
        LensNotifier::newVendorRegistered($vendor);

        $this->assertTrue($this->saw($admin->fresh(), 'New account'));
        $this->assertTrue($this->saw($user->fresh(), 'Welcome to Lens'));
        $this->assertGreaterThan($before, $admin->fresh()->notifications()->count());
        $registration = $admin->notifications()
            ->where('data->event', LensNotifier::ACCOUNT_REGISTERED)
            ->where('data->vendor_id', $vendor->id)
            ->firstOrFail();
        $vendorUrl = \App\Filament\Resources\VendorResource::getUrl('edit', ['record' => $vendor]);
        $this->assertSame($vendorUrl, $registration->data['admin_url'] ?? null);
        $renderedNotification = \Filament\Notifications\Notification::fromDatabase($registration)
            ->inline()
            ->toHtml();
        $this->assertStringContainsString('href="'.e($vendorUrl).'"', $renderedNotification);
        $this->assertStringContainsString(
            '<a href="'.e($vendorUrl).'">New account</a>',
            $renderedNotification,
        );

        $vendor->update(['verification_status' => 'verified']);
        $this->assertTrue($this->saw($user->fresh(), 'Account approved'));

        $vendor->update(['verification_status' => 'rejected', 'verification_notes' => 'Incomplete ID']);
        $this->assertTrue($this->saw($user->fresh(), 'Account rejected'));
    }

    public function test_legacy_vendor_registration_notifications_open_the_vendor_editor(): void
    {
        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();
        $user = User::query()->create([
            'name' => 'Legacy Vendor',
            'email' => 'legacy-vendor@lens.app',
            'password' => 'password',
            'role' => 'vendor',
            'is_active' => true,
        ]);
        $vendor = Vendor::query()->create([
            'user_id' => $user->id,
            'vendor_type_id' => Vendor::query()->firstOrFail()->vendor_type_id,
            'display_name' => 'Legacy Vendor',
            'verification_status' => 'pending',
            'is_active' => true,
        ]);
        $oldUrl = \App\Filament\Resources\VendorResource::getUrl('index');
        $notification = $admin->notifications()->create([
            'id' => (string) Str::uuid(),
            'type' => LensAlert::class,
            'data' => [
                'title' => 'New account',
                'body' => 'Legacy Vendor registered as vendor.',
                'event' => LensNotifier::ACCOUNT_REGISTERED,
                'admin_url' => $oldUrl,
                'actions' => [['name' => 'open', 'url' => $oldUrl]],
            ],
        ]);

        $migration = require database_path(
            'migrations/2026_12_05_000001_backfill_vendor_registration_notification_links.php',
        );
        $migration->up();

        $notification->refresh();
        $vendorUrl = \App\Filament\Resources\VendorResource::getUrl('edit', ['record' => $vendor]);
        $this->assertSame($vendor->id, $notification->data['vendor_id'] ?? null);
        $this->assertSame($vendorUrl, $notification->data['admin_url'] ?? null);
        $this->assertSame($vendorUrl, $notification->data['actions'][0]['url'] ?? null);
        $this->assertStringContainsString(
            '<a href="'.e($vendorUrl).'">New account</a>',
            $notification->data['title'] ?? '',
        );
    }

    public function test_booking_payment_message_status_cancel_review_offer_and_money(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $vendorUser = User::query()->where('email', 'vendor@lens.app')->firstOrFail();
        $vendor = $vendorUser->vendor;
        $admin = User::query()->where('email', 'admin@lens.app')->firstOrFail();

        $booking = Booking::query()->create([
            'reference' => 'LN-NOTE-1',
            'client_id' => $client->id,
            'vendor_id' => $vendor->id,
            'status' => 'pending',
            'scheduled_at' => now()->addDays(9),
            'session_price' => 1800,
            'escrow_status' => 'none',
            'payout_status' => 'none',
        ]);

        $this->assertTrue($this->saw($vendorUser->fresh(), 'New client request'));
        $this->assertTrue($this->saw($admin->fresh(), 'New request'));
        $staffNotification = $admin->notifications()
            ->where('data->event', LensNotifier::BOOKING_CREATED)
            ->latest()
            ->firstOrFail();
        $bookingUrl = \App\Filament\Resources\BookingResource::getUrl('edit', ['record' => $booking]);
        $this->assertSame(
            $bookingUrl,
            $staffNotification->data['actions'][0]['url'] ?? null,
        );
        $renderedNotification = \Filament\Notifications\Notification::fromDatabase($staffNotification)
            ->inline()
            ->toHtml();
        $this->assertStringContainsString('href="'.e($bookingUrl).'"', $renderedNotification);
        $this->assertStringContainsString('New request</a>', $renderedNotification);
        Livewire::test(ListNotifications::class)
            ->assertCanSeeTableRecords([$staffNotification])
            ->assertSee('New request');

        app(BookingWorkflow::class)->accept($booking->fresh());
        $this->assertTrue($this->saw($client->fresh(), 'Request accepted'));

        app(EscrowService::class)->checkout($booking->fresh());
        $this->assertTrue($this->saw($client->fresh(), 'Payment received'));
        $this->assertTrue($this->saw($vendorUser->fresh(), 'Payment received'));

        $conversation = $booking->conversation()->first();
        if (! $conversation) {
            $conversation = $booking->conversation()->create([
                'client_id' => $client->id,
                'vendor_id' => $vendor->id,
            ]);
        }
        Message::query()->create([
            'conversation_id' => $conversation->id,
            'sender_id' => $client->id,
            'body' => 'What time should we meet?',
        ]);
        $this->assertTrue($this->saw($vendorUser->fresh(), 'New message'));

        app(CancellationService::class)->cancel($booking->fresh(), 'client', 'Plans changed');
        $this->assertTrue($this->saw($client->fresh(), 'Booking cancelled'));
        $this->assertTrue($this->saw($vendorUser->fresh(), 'Booking cancelled'));
        $this->assertTrue($this->saw($client->fresh(), 'Refund received'));

        $paid = Booking::query()->create([
            'reference' => 'LN-NOTE-2',
            'client_id' => $client->id,
            'vendor_id' => $vendor->id,
            'status' => 'accepted',
            'scheduled_at' => now()->addDays(14),
            'session_price' => 1800,
            'escrow_status' => 'none',
            'payout_status' => 'none',
        ]);
        $escrow = app(EscrowService::class);
        $delivery = app(DeliveryService::class);
        $escrow->checkout($paid);
        $delivery->upload($paid->fresh(), 'deliverables/note.jpg', 'note.jpg');
        $delivery->approve($paid->fresh());
        $this->assertTrue($this->saw($vendorUser->fresh(), 'Payout queued'));
        $this->assertTrue($this->saw($vendorUser->fresh(), 'Commission posted'));

        app(ReviewService::class)->submit($paid->fresh(), 5, 'Excellent');
        $this->assertTrue($this->saw($vendorUser->fresh(), 'New star rating'));

        app(WalletService::class)->topUp($client, 50, 'Test top-up');
        $this->assertTrue($this->saw($client->fresh(), 'Wallet top-up'));

        $coupon = Coupon::query()->create([
            'code' => 'PING50',
            'label' => 'Ping credit',
            'campaign' => Coupon::CAMPAIGN_USER,
            'type' => Coupon::TYPE_WALLET,
            'amount' => 50,
            'user_id' => $client->id,
            'max_uses' => 1,
            'is_active' => true,
        ]);
        $coupon->assignedUsers()->sync([$client->id]);
        LensNotifier::announceOffer($coupon->fresh(['assignedUsers', 'user']));
        $this->assertTrue($this->saw($client->fresh(), 'New offer'));

        app(WalletService::class)->redeemCoupon($client->fresh(), $coupon->fresh());
        $this->assertTrue($this->saw($client->fresh(), 'Offer credited'));
    }

    public function test_alerts_email_when_delivery_is_on(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();

        Notification::fake();
        LensNotifier::toUser($client, LensNotifier::PAYMENT, 'Payment received', 'EGP 100 held in escrow.');

        Notification::assertSentTo($client, LensAlert::class, function (LensAlert $alert, array $channels): bool {
            return $alert->title === 'Payment received'
                && in_array('database', $channels, true)
                && in_array('mail', $channels, true);
        });
    }

    public function test_message_email_can_be_turned_off(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        Setting::setGroupValues('notifications', array_merge(LensNotifier::defaults(), [
            'email_messages' => false,
        ]));

        Notification::fake();
        LensNotifier::toUser($client, LensNotifier::MESSAGE, 'New message', 'What time should we meet?');

        Notification::assertSentTo($client, LensAlert::class, function (LensAlert $alert, array $channels): bool {
            return in_array('database', $channels, true)
                && ! in_array('mail', $channels, true);
        });
    }

    public function test_admin_can_save_email_and_message_settings(): void
    {
        Livewire::test(NotificationSettings::class)
            ->set('data.email_enabled', true)
            ->set('data.email_messages', false)
            ->set('data.email_message_preview', false)
            ->set('data.payment', true)
            ->call('save')
            ->assertHasNoFormErrors();

        $this->assertTrue((bool) Setting::getValue('notifications.email_enabled', false));
        $this->assertFalse((bool) Setting::getValue('notifications.email_messages', true));
        $this->assertFalse((bool) Setting::getValue('notifications.email_message_preview', true));
    }

    protected function saw(User $user, string $title): bool
    {
        return $user->notifications()->get()->contains(
            fn ($n) => html_entity_decode(strip_tags((string) ($n->data['title'] ?? ''))) === $title,
        );
    }
}
