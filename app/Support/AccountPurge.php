<?php

namespace App\Support;

use App\Models\User;
use App\Models\Vendor;
use Illuminate\Support\Facades\DB;

class AccountPurge
{
    public static bool $deletingUser = false;

    public static function forgetEmail(?string $email): void
    {
        $email = EmailIdentity::normalize((string) $email);
        if ($email === '') {
            return;
        }

        DB::table('register_email_otps')->where('email', $email)->delete();
        DB::table('password_reset_tokens')->where('email', $email)->delete();
    }

    public static function beforeUserDelete(User $user): void
    {
        self::forgetEmail($user->email);
        $user->notifications()->delete();

        $vendor = $user->vendor()->first();
        if (! $vendor) {
            return;
        }

        self::$deletingUser = true;
        try {
            $vendor->delete();
        } finally {
            self::$deletingUser = false;
        }
    }

    public static function afterVendorDelete(Vendor $vendor): void
    {
        if (self::$deletingUser) {
            return;
        }

        $user = $vendor->user;
        if ($user) {
            $user->delete();
        }
    }
}
