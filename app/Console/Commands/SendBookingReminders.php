<?php

namespace App\Console\Commands;

use App\Models\Booking;
use App\Models\User;
use App\Support\ClientPreferences;
use App\Support\Feature;
use App\Support\LensNotifier;
use Illuminate\Console\Command;

class SendBookingReminders extends Command
{
    protected $signature = 'lens:send-booking-reminders';

    protected $description = 'Notify clients and vendors before upcoming booking sessions.';

    /**
     * Reminder windows keyed by stored flag → hours before session.
     *
     * @var array<string, int>
     */
    protected array $windows = [
        '24h' => 24,
        '2h' => 2,
    ];

    public function handle(): int
    {
        if (! Feature::enabled('notifications') || ! Feature::enabled('bookings')) {
            $this->info('Notifications or bookings are disabled — skipped.');

            return self::SUCCESS;
        }

        $sent = 0;

        foreach ($this->windows as $key => $hours) {
            $sent += $this->sendWindow($key, $hours);
        }

        $this->info("Sent {$sent} booking reminder notification(s).");

        return self::SUCCESS;
    }

    protected function sendWindow(string $key, int $hours): int
    {
        // Cron every 15m: catch bookings that are about $hours away (± buffer).
        $from = now()->addHours($hours)->subMinutes(25);
        $to = now()->addHours($hours)->addMinutes(10);

        $bookings = Booking::query()
            ->with(['client', 'vendor.user'])
            ->whereNotNull('scheduled_at')
            ->whereBetween('scheduled_at', [$from, $to])
            ->whereIn('status', ['pending', 'accepted', 'checked_in', 'in_progress'])
            ->where(function ($query) use ($key): void {
                $query->whereNull('reminder_sent')
                    ->orWhereNull('reminder_sent->'.$key);
            })
            ->get();

        $count = 0;

        foreach ($bookings as $booking) {
            $when = $booking->scheduled_at?->timezone(config('app.timezone'));
            if (! $when) {
                continue;
            }

            $label = $key === '24h' ? 'tomorrow' : 'in about 2 hours';
            $timeLabel = $when->format('l, j M · g:i A');
            $title = 'Upcoming session';
            $body = $booking->reference.' is '.$label.' ('.$timeLabel.')'
                .($booking->location_text ? ' · '.$booking->location_text : '').'.';
            $link = array_merge(
                LensNotifier::bookingLink($booking),
                ['reminder' => $key],
            );

            if ($booking->client && $this->wantsReminder($booking->client)) {
                LensNotifier::toUser(
                    $booking->client,
                    LensNotifier::BOOKING_REMINDER,
                    $title,
                    $body,
                    $link,
                );
                $count++;
            }

            if ($booking->vendor?->user && $this->wantsReminder($booking->vendor->user)) {
                LensNotifier::toUser(
                    $booking->vendor->user,
                    LensNotifier::BOOKING_REMINDER,
                    $title,
                    $body,
                    $link,
                );
                $count++;
            }

            $sent = is_array($booking->reminder_sent) ? $booking->reminder_sent : [];
            $sent[$key] = now()->toIso8601String();
            $booking->forceFill(['reminder_sent' => $sent])->saveQuietly();
        }

        return $count;
    }

    protected function wantsReminder(User $user): bool
    {
        $settings = ClientPreferences::merge($user->app_settings, $user->locale ?: 'en');

        return (bool) ($settings['push_notifications'] ?? true)
            && (bool) ($settings['booking_reminders'] ?? true);
    }
}
