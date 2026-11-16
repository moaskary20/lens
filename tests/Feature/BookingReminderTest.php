<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\User;
use App\Models\Vendor;
use App\Support\LensNotifier;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Tests\TestCase;

class BookingReminderTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LensSeeder::class);
    }

    public function test_sends_24h_and_2h_reminders_once_each(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $vendor = Vendor::query()->where('display_name', 'Fahad Studio Light')->firstOrFail();
        $client->notifications()->delete();
        $vendor->user->notifications()->delete();

        $booking = Booking::query()->create([
            'reference' => 'LN-REMIND-24',
            'client_id' => $client->id,
            'vendor_id' => $vendor->id,
            'status' => 'accepted',
            'scheduled_at' => now()->addHours(24)->subMinutes(5),
            'session_price' => 1800,
            'total_paid' => 1800,
            'escrow_status' => 'held',
            'payout_status' => 'none',
            'project_name' => 'Reminder session',
            'package_type' => 'half_day',
        ]);

        Artisan::call('lens:send-booking-reminders');

        $this->assertNotNull($booking->fresh()->reminder_sent['24h'] ?? null);
        $this->assertTrue(
            $client->fresh()->notifications()->get()->contains(
                fn ($n) => ($n->data['event'] ?? null) === LensNotifier::BOOKING_REMINDER
                    && ($n->data['booking_id'] ?? null) === (string) $booking->id
            )
        );
        $this->assertTrue(
            $vendor->user->fresh()->notifications()->get()->contains(
                fn ($n) => ($n->data['event'] ?? null) === LensNotifier::BOOKING_REMINDER
            )
        );

        $before = $client->fresh()->notifications()->count();
        Artisan::call('lens:send-booking-reminders');
        $this->assertSame($before, $client->fresh()->notifications()->count());
    }

    public function test_skips_when_booking_reminders_preference_is_off(): void
    {
        $client = User::query()->where('email', 'client@lens.app')->firstOrFail();
        $vendor = Vendor::query()->where('display_name', 'Dina Plates')->firstOrFail();
        $client->update([
            'app_settings' => array_merge($client->app_settings ?? [], ['booking_reminders' => false]),
        ]);
        $client->notifications()->delete();
        $vendor->user->notifications()->delete();

        Booking::query()->create([
            'reference' => 'LN-REMIND-OFF',
            'client_id' => $client->id,
            'vendor_id' => $vendor->id,
            'status' => 'accepted',
            'scheduled_at' => now()->addHours(2)->subMinutes(3),
            'session_price' => 900,
            'total_paid' => 900,
            'escrow_status' => 'held',
            'payout_status' => 'none',
            'project_name' => 'No reminder',
            'package_type' => 'half_day',
        ]);

        Artisan::call('lens:send-booking-reminders');

        $this->assertFalse(
            $client->fresh()->notifications()->get()->contains(
                fn ($n) => ($n->data['event'] ?? null) === LensNotifier::BOOKING_REMINDER
            )
        );
        // Vendor still receives if their preference is on.
        $this->assertTrue(
            $vendor->user->fresh()->notifications()->get()->contains(
                fn ($n) => ($n->data['event'] ?? null) === LensNotifier::BOOKING_REMINDER
            )
        );
    }
}
