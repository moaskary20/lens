<?php

namespace App\Notifications;

use App\Support\LensNotifier;
use Filament\Actions\Action;
use Filament\Notifications\Notification as FilamentNotification;
use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class LensAlert extends Notification
{
    use Queueable;

    /**
     * @param  array<string, mixed>  $data
     */
    public function __construct(
        public string $title,
        public string $body,
        public string $event = 'general',
        public array $data = [],
    ) {}

    /**
     * @return list<string>
     */
    public function via(object $notifiable): array
    {
        $channels = ['database', 'fcm'];

        if (LensNotifier::shouldEmail($this->event, $notifiable instanceof \App\Models\User ? $notifiable : null)) {
            $channels[] = 'mail';
        }

        return $channels;
    }

    public function toMail(object $notifiable): MailMessage
    {
        $body = $this->body;
        if ($this->event === LensNotifier::MESSAGE && ! LensNotifier::messagePreviewEnabled()) {
            $body = 'You have a new message on Lens.';
        }

        return (new MailMessage)
            ->subject($this->title)
            ->greeting($this->title)
            ->line($body);
    }

    /**
     * @return array<string, mixed>
     */
    public function toDatabase(object $notifiable): array
    {
        $notification = FilamentNotification::make()
            ->title($this->title)
            ->body($this->body);

        // Filament database notifications only open through action buttons.
        $adminUrl = $this->data['admin_url'] ?? null;
        if ($notifiable instanceof \App\Models\User && $notifiable->isStaff()) {
            $adminUrl = LensNotifier::adminUrl($this->event, array_merge(
                ['body' => $this->body],
                $this->data,
            ));

            if (
                $this->event === LensNotifier::BOOKING_CREATED
                || ($this->event === LensNotifier::ACCOUNT_REGISTERED && isset($this->data['vendor_id']))
            ) {
                $notification->title(sprintf(
                    '<a href="%s">%s</a>',
                    e($adminUrl),
                    e($this->title),
                ));
            }
        }

        if (is_string($adminUrl) && filled($adminUrl)) {
            $notification->actions([
                Action::make('open')
                    ->label('Open')
                    ->button()
                    ->url($adminUrl),
            ]);
        }

        $payload = $notification->getDatabaseMessage();

        $payload['event'] = $this->event;

        foreach ($this->data as $key => $value) {
            if (is_scalar($value) || $value === null) {
                $payload[$key] = $value;
            }
        }

        return $payload;
    }
}
