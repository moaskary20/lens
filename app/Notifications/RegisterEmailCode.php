<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class RegisterEmailCode extends Notification
{
    use Queueable;

    public function __construct(public string $code) {}

    /**
     * @return list<string>
     */
    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Your Lens verification code')
            ->greeting('Verify your email')
            ->line('Use this code in the Lens app to continue creating your account.')
            ->line('Your code: '.$this->code)
            ->line('This code expires in 15 minutes.')
            ->line('If you did not start a Lens registration, you can ignore this email.');
    }
}
