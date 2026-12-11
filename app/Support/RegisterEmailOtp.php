<?php

namespace App\Support;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class RegisterEmailOtp
{
    public static function send(string $email): string
    {
        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        DB::table('register_email_otps')->updateOrInsert(
            ['email' => $email],
            [
                'code_hash' => Hash::make($code),
                'token' => null,
                'verified_at' => null,
                'attempts' => 0,
                'expires_at' => now()->addMinutes(15),
                'updated_at' => now(),
                'created_at' => now(),
            ],
        );

        return $code;
    }

    public static function verify(string $email, string $code): string
    {
        $row = DB::table('register_email_otps')->where('email', $email)->first();
        if (! $row || now()->greaterThan($row->expires_at)) {
            throw ValidationException::withMessages([
                'code' => 'That verification code is invalid or has expired.',
            ]);
        }

        if (filled($row->verified_at) && filled($row->token) && Hash::check($code, $row->code_hash)) {
            return (string) $row->token;
        }

        if (filled($row->verified_at)) {
            throw ValidationException::withMessages([
                'code' => 'That verification code is invalid or has expired.',
            ]);
        }

        if ((int) $row->attempts >= 8) {
            throw ValidationException::withMessages([
                'code' => 'Too many attempts. Request a new code.',
            ]);
        }

        if (! Hash::check($code, $row->code_hash)) {
            DB::table('register_email_otps')->where('id', $row->id)->increment('attempts');

            throw ValidationException::withMessages([
                'code' => 'That verification code is invalid or has expired.',
            ]);
        }

        $token = Str::random(64);
        DB::table('register_email_otps')->where('id', $row->id)->update([
            'token' => $token,
            'verified_at' => now(),
            'expires_at' => now()->addHours(2),
            'updated_at' => now(),
        ]);

        return $token;
    }

    public static function consume(string $email, string $token): void
    {
        $row = DB::table('register_email_otps')
            ->where('email', $email)
            ->where('token', $token)
            ->whereNotNull('verified_at')
            ->first();

        if (! $row || now()->greaterThan($row->expires_at)) {
            throw ValidationException::withMessages([
                'email_token' => 'Verify your email before creating the account.',
            ]);
        }

        DB::table('register_email_otps')->where('id', $row->id)->delete();
    }
}
