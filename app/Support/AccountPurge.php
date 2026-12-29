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

        DB::table('register_email_otps')->whereRaw('LOWER(email) = ?', [$email])->delete();
        DB::table('password_reset_tokens')->whereRaw('LOWER(email) = ?', [$email])->delete();
    }

    public static function beforeUserDelete(User $user): void
    {
        self::forgetEmail($user->email);
        $user->notifications()->delete();
        DB::table('sessions')->where('user_id', $user->id)->delete();

        $vendor = $user->vendor()->first();
        if (! $vendor) {
            return;
        }

        self::forgetEmail($vendor->contact_email);

        self::$deletingUser = true;
        try {
            $vendor->delete();
        } finally {
            self::$deletingUser = false;
        }
    }

    public static function afterVendorDelete(Vendor $vendor): void
    {
        self::forgetEmail($vendor->contact_email);

        if (self::$deletingUser) {
            return;
        }

        $user = $vendor->user_id ? User::query()->find($vendor->user_id) : null;
        if ($user) {
            $user->delete();
        }
    }
}
