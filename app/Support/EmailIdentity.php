<?php

namespace App\Support;

use App\Models\User;
use App\Models\Vendor;
use Illuminate\Validation\ValidationException;

class EmailIdentity
{
    public static function normalize(string $email): string
    {
        return mb_strtolower(trim($email));
    }

    public static function owner(string $email): ?User
    {
        $email = self::normalize($email);

        return User::query()->whereRaw('LOWER(email) = ?', [$email])->first();
    }

    public static function takenAsVendor(string $email): bool
    {
        $email = self::normalize($email);
        $user = self::owner($email);
        if ($user?->isVendor()) {
            return true;
        }

        return Vendor::query()->whereRaw('LOWER(contact_email) = ?', [$email])->exists();
    }

    public static function assertAvailable(string $email, ?string $forRole = null, ?int $ignoreUserId = null): void
    {
        $email = self::normalize($email);
        $user = self::owner($email);
        if ($user && $ignoreUserId !== null && (int) $user->id === $ignoreUserId) {
            $user = null;
        }
        $asVendor = self::takenAsVendor($email);
        if ($ignoreUserId !== null && $asVendor) {
            $owner = self::owner($email);
            if ($owner && (int) $owner->id === $ignoreUserId) {
                $asVendor = Vendor::query()
                    ->whereRaw('LOWER(contact_email) = ?', [$email])
                    ->where('user_id', '!=', $ignoreUserId)
                    ->exists();
            }
        }

        if ($user === null && ! $asVendor) {
            return;
        }

        if ($forRole === 'client' && $asVendor) {
            throw ValidationException::withMessages([
                'email' => 'This email is already registered as a vendor.',
            ]);
        }

        if ($forRole === 'vendor' && $user !== null && ! $asVendor) {
            throw ValidationException::withMessages([
                'email' => 'This email is already registered as a client.',
            ]);
        }

        if ($asVendor) {
            throw ValidationException::withMessages([
                'email' => 'This email is already registered as a vendor.',
            ]);
        }

        throw ValidationException::withMessages([
            'email' => 'This email is already registered.',
        ]);
    }
}
