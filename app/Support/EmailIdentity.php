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

    public static function takenAsVendor(string $email, ?int $ignoreUserId = null): bool
    {
        $email = self::normalize($email);
        $user = self::owner($email);
        if ($user?->isVendor() && ($ignoreUserId === null || (int) $user->id !== $ignoreUserId)) {
            return true;
        }

        return Vendor::query()
            ->whereRaw('LOWER(contact_email) = ?', [$email])
            ->when($ignoreUserId !== null, fn ($query) => $query->where('user_id', '!=', $ignoreUserId))
            ->exists();
    }

    public static function assertAvailable(string $email, ?string $forRole = null, ?int $ignoreUserId = null): void
    {
        $email = self::normalize($email);
        $user = self::owner($email);
        if ($user && $ignoreUserId !== null && (int) $user->id === $ignoreUserId) {
            $user = null;
        }
        $asVendor = self::takenAsVendor($email, $ignoreUserId);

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
