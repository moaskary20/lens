<?php

namespace App\Support;

use App\Models\Booking;
use App\Models\Coupon;
use App\Models\Setting;
use App\Models\User;
use App\Models\Vendor;
use App\Notifications\LensAlert;
use LogicException;

class LensNotifier
{
    public const ACCOUNT_REGISTERED = 'account_registered';

    public const ACCOUNT_APPROVED = 'account_approved';

    public const ACCOUNT_REJECTED = 'account_rejected';

    public const BOOKING_CREATED = 'booking_created';

    public const BOOKING_ACCEPTED = 'booking_accepted';

    public const PAYMENT = 'payment';

    public const MESSAGE = 'message';

    public const BOOKING_STATUS = 'booking_status';

    public const BOOKING_CANCELLED = 'booking_cancelled';

    public const BOOKING_REMINDER = 'booking_reminder';

    public const REVIEW = 'review';

    public const OFFER = 'offer';

    public const COMMISSION = 'commission';

    public const PAYOUT = 'payout_transfer';

    public const APP_NOTICE = 'app_notice';

    public const ISSUE_REPORTED = 'issue_reported';

    public const ISSUE_UPDATED = 'issue_updated';

    protected static bool $muted = false;

    /**
     * @var array<string, array{label: string, description: string, default: bool}>
     */
    public const EVENTS = [
        self::ACCOUNT_REGISTERED => ['label' => 'New account', 'description' => 'Staff are told when a client or vendor registers', 'default' => true],
        self::ACCOUNT_APPROVED => ['label' => 'Account approved', 'description' => 'Vendor is told when verification is accepted', 'default' => true],
        self::ACCOUNT_REJECTED => ['label' => 'Account rejected', 'description' => 'Vendor is told when verification is rejected', 'default' => true],
        self::BOOKING_CREATED => ['label' => 'New request', 'description' => 'Vendor and staff are told when a client sends a booking', 'default' => true],
        self::BOOKING_ACCEPTED => ['label' => 'Request accepted', 'description' => 'Client is told when the vendor accepts', 'default' => true],
        self::PAYMENT => ['label' => 'Payment', 'description' => 'Client and vendor are told when checkout is held in escrow', 'default' => true],
        self::MESSAGE => ['label' => 'New message', 'description' => 'The other party is told when chat is posted', 'default' => true],
        self::BOOKING_STATUS => ['label' => 'Booking status', 'description' => 'Client and vendor are told when the session status changes', 'default' => true],
        self::BOOKING_CANCELLED => ['label' => 'Booking cancelled', 'description' => 'Both parties are told when a session is cancelled', 'default' => true],
        self::BOOKING_REMINDER => ['label' => 'Booking reminder', 'description' => 'Client and vendor are reminded before a session starts', 'default' => true],
        self::REVIEW => ['label' => 'Rating', 'description' => 'Vendor is told when a client leaves stars', 'default' => true],
        self::OFFER => ['label' => 'Offers', 'description' => 'Clients (and the vendor if targeted) are told about coupons and offers', 'default' => true],
        self::COMMISSION => ['label' => 'Commissions', 'description' => 'Vendor is told when platform commission is posted', 'default' => true],
        self::PAYOUT => ['label' => 'Money transfers', 'description' => 'Wallet top-ups, refunds, and payouts', 'default' => true],
        self::APP_NOTICE => ['label' => 'App notice', 'description' => 'Manual alerts staff send into the client app inbox', 'default' => true],
        self::ISSUE_REPORTED => ['label' => 'App issue', 'description' => 'Staff are told when someone submits Report an Issue from the app', 'default' => true],
        self::ISSUE_UPDATED => ['label' => 'Issue update', 'description' => 'The reporter is told when support receives or replies to an issue', 'default' => true],
    ];

    public static function mute(): void
    {
        self::$muted = true;
    }

    public static function unmute(): void
    {
        self::$muted = false;
    }

    public static function muted(): bool
    {
        return self::$muted;
    }

    /**
     * @return array<string, bool>
     */
    public static function channelDefaults(): array
    {
        return [
            'email_enabled' => true,
            'email_messages' => true,
            'email_message_preview' => true,
        ];
    }

    /**
     * @return array<string, bool>
     */
    public static function defaults(): array
    {
        return array_merge(
            self::channelDefaults(),
            collect(self::EVENTS)
                ->mapWithKeys(fn (array $item, string $key) => [$key => $item['default']])
                ->all(),
        );
    }

    public static function emailEnabled(): bool
    {
        return (bool) Setting::getValue('notifications.email_enabled', true);
    }

    public static function messageEmailEnabled(): bool
    {
        return (bool) Setting::getValue('notifications.email_messages', true);
    }

    public static function messagePreviewEnabled(): bool
    {
        return (bool) Setting::getValue('notifications.email_message_preview', true);
    }

    public static function shouldEmail(string $event, ?User $user = null): bool
    {
        if (! self::emailEnabled() || ($user && ! filled($user->email))) {
            return false;
        }

        if ($event === self::MESSAGE && ! self::messageEmailEnabled()) {
            return false;
        }

        return true;
    }

    /**
     * @return array<string, string>
     */
    public static function labels(): array
    {
        return collect(self::EVENTS)
            ->mapWithKeys(fn (array $item, string $key) => [$key => $item['label']])
            ->all();
    }

    /**
     * Deep-link payload so the mobile app can open the related screen.
     *
     * @return array<string, string>
     */
    public static function bookingLink(Booking $booking, string $screen = 'bookings'): array
    {
        return array_filter([
            'screen' => $screen,
            'booking_id' => (string) $booking->id,
            'reference' => (string) $booking->reference,
        ], fn ($value) => filled($value));
    }

    /**
     * @param  array<string, scalar|null>  $extra
     * @return array<string, string>
     */
    public static function screenLink(string $screen, array $extra = []): array
    {
        $payload = ['screen' => $screen];
        foreach ($extra as $key => $value) {
            if ($value === null || $value === '') {
                continue;
            }
            $payload[$key] = is_string($value) ? $value : (string) $value;
        }

        return $payload;
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public static function toUser(?User $user, string $event, string $title, string $body, array $data = []): void
    {
        if (self::$muted || ! $user || ! Feature::enabled('notifications') || ! self::eventEnabled($event)) {
            return;
        }

        $user->notify(new LensAlert($title, $body, $event, $data));
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public static function vendor(?Vendor $vendor, string $event, string $title, string $body, array $data = []): void
    {
        self::toUser($vendor?->user, $event, $title, $body, $data);
    }

    /**
     * @param  string|null  $adminUrl  Filament page the staff notification opens (shown as an Open button).
     * @param  array<string, mixed>  $extra
     */
    public static function staff(string $event, string $title, string $body, ?int $exceptUserId = null, ?string $adminUrl = null, array $extra = []): void
    {
        $data = $extra;
        if (filled($adminUrl)) {
            $data['admin_url'] = $adminUrl;
        }

        User::query()
            ->whereIn('role', ['admin', 'supervisor'])
            ->where('is_active', true)
            ->when($exceptUserId, fn ($query) => $query->where('id', '!=', $exceptUserId))
            ->each(fn (User $user) => self::toUser($user, $event, $title, $body, $data));
    }

    /**
     * Admin-panel page a staff notification should open. Always returns a URL so
     * every notification in the admin bell is clickable. Prefers the related record
     * (e.g. the new booking) over a list page.
     *
     * @param  array<string, mixed>  $data
     */
    public static function adminUrl(string $event, array $data = []): string
    {
        try {
            if ($url = self::recordAdminUrl($event, $data)) {
                return $url;
            }

            $explicit = $data['admin_url'] ?? null;
            if (is_string($explicit) && filled($explicit) && ! self::isAdminListUrl($explicit)) {
                return $explicit;
            }

            return match ($event) {
                self::ACCOUNT_REGISTERED, self::ACCOUNT_APPROVED, self::ACCOUNT_REJECTED => \App\Filament\Resources\VendorResource::getUrl('index'),
                self::BOOKING_CREATED, self::BOOKING_ACCEPTED, self::PAYMENT, self::BOOKING_STATUS, self::BOOKING_CANCELLED, self::BOOKING_REMINDER => \App\Filament\Resources\BookingResource::getUrl('index'),
                self::MESSAGE => \App\Filament\Resources\ConversationResource::getUrl('index'),
                self::REVIEW => \App\Filament\Resources\ReviewResource::getUrl('index'),
                self::OFFER => \App\Filament\Resources\CouponResource::getUrl('index'),
                self::COMMISSION, self::PAYOUT => \App\Filament\Resources\PayoutResource::getUrl('index'),
                self::ISSUE_REPORTED, self::ISSUE_UPDATED => \App\Filament\Resources\IssueReportResource::getUrl('index'),
                default => \App\Filament\Resources\NotificationResource::getUrl('index'),
            };
        } catch (\Throwable) {
            return url('/admin');
        }
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public static function recordAdminUrl(string $event, array $data = []): ?string
    {
        $id = fn (string $key): ?int => filled($data[$key] ?? null) && is_numeric($data[$key]) ? (int) $data[$key] : null;

        if ($record = $id('withdrawal_request_id')) {
            return \App\Filament\Resources\WithdrawalRequestResource::getUrl('edit', ['record' => $record]);
        }
        if ($record = $id('dispute_id')) {
            return \App\Filament\Resources\DisputeResource::getUrl('edit', ['record' => $record]);
        }
        if ($record = $id('issue_id')) {
            return \App\Filament\Resources\IssueReportResource::getUrl('edit', ['record' => $record]);
        }
        if ($record = $id('vendor_id')) {
            return \App\Filament\Resources\VendorResource::getUrl('edit', ['record' => $record]);
        }
        if ($record = $id('conversation_id')) {
            return \App\Filament\Resources\ConversationResource::getUrl('edit', ['record' => $record]);
        }

        $bookingId = $id('booking_id');
        if (! $bookingId && self::isBookingEvent($event)) {
            $bookingId = self::bookingIdFromPayload($data);
        }
        if ($bookingId) {
            return \App\Filament\Resources\BookingResource::getUrl('edit', ['record' => $bookingId]);
        }

        return null;
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public static function bookingIdFromPayload(array $data): ?int
    {
        $reference = $data['reference'] ?? null;
        if (is_string($reference) && filled($reference)) {
            $id = Booking::query()->where('reference', $reference)->value('id');
            if ($id) {
                return (int) $id;
            }
        }

        $body = $data['body'] ?? '';
        if (is_string($body) && preg_match('/sent (?:request )?([A-Za-z0-9-]+)\./', $body, $match) === 1) {
            $id = Booking::query()->where('reference', $match[1])->value('id');
            if ($id) {
                return (int) $id;
            }
        }

        return null;
    }

    public static function isBookingEvent(string $event): bool
    {
        return in_array($event, [
            self::BOOKING_CREATED,
            self::BOOKING_ACCEPTED,
            self::PAYMENT,
            self::BOOKING_STATUS,
            self::BOOKING_CANCELLED,
            self::BOOKING_REMINDER,
            self::COMMISSION,
        ], true);
    }

    public static function isAdminListUrl(string $url): bool
    {
        $path = rtrim((string) parse_url($url, PHP_URL_PATH), '/');

        return (bool) preg_match('#/admin/(bookings|vendors|conversations|reviews|coupons|payouts|issue-reports|notification-log|withdrawal-requests)?$#', $path);
    }

    public static function newVendorRegistered(Vendor $vendor): void
    {
        $vendor->loadMissing('user');
        $user = $vendor->user;
        if (!$user) {
            throw new LogicException('A registered vendor must have an associated user.');
        }

        self::staff(
            self::ACCOUNT_REGISTERED,
            'New account',
            $user->name.' registered as vendor.',
            $user->id,
            \App\Filament\Resources\VendorResource::getUrl('edit', ['record' => $vendor]),
            ['vendor_id' => $vendor->id],
        );
    }

    public static function payment(Booking $booking): void
    {
        $booking->loadMissing(['client', 'vendor.user']);
        $amount = number_format((float) $booking->total_paid, 2).' '.Finance::currency();
        $body = $booking->reference.' · '.$amount.' held in escrow.';

        $link = self::bookingLink($booking);
        self::toUser($booking->client, self::PAYMENT, 'Payment received', 'Your payment for '.$body, $link);
        self::vendor($booking->vendor, self::PAYMENT, 'Payment received', 'Client paid '.$body, $link);
    }

    public static function announceOffer(Coupon $coupon): void
    {
        $coupon->loadMissing(['assignedUsers', 'user', 'vendor.user']);
        $label = $coupon->code.($coupon->label ? ' — '.$coupon->label : '');
        $body = $label.' is now available on Lens.';
        $ids = [];

        foreach ($coupon->assignedUsers as $user) {
            self::toUser($user, self::OFFER, 'New offer', $body);
            $ids[] = $user->id;
        }

        if ($coupon->user && ! in_array($coupon->user_id, $ids, true)) {
            self::toUser($coupon->user, self::OFFER, 'New offer', $body);
        }

        if ($coupon->vendor?->user) {
            self::vendor($coupon->vendor, self::OFFER, 'Offer on your profile', $body);
        }
    }

    /**
     * @param  list<User>|null  $users
     */
    public static function toClients(string $title, string $body, ?iterable $users = null): int
    {
        $query = $users === null
            ? User::query()->where('role', 'client')->where('is_active', true)
            : null;
        $targets = $query ? $query->get() : collect($users);
        $count = 0;

        foreach ($targets as $user) {
            if (! $user instanceof User) {
                continue;
            }
            self::toUser($user, self::APP_NOTICE, $title, $body);
            $count++;
        }

        return $count;
    }

    public static function eventEnabled(string $event): bool
    {
        $default = self::EVENTS[$event]['default'] ?? true;

        return (bool) Setting::getValue('notifications.'.$event, $default);
    }
}
