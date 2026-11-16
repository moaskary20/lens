<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class PasswordResetCode extends Notification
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
            ->subject('Your Lens password reset code')
            ->greeting('Reset your Lens password')
            ->line('Use this code in the Lens app to choose a new password.')
            ->line('Your code: '.$this->code)
            ->line('This code expires in 60 minutes.')
            ->line('If you did not ask to reset your password, you can ignore this email.');
    }
}
