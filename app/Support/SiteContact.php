<?php

namespace App\Support;

use App\Models\Setting;

class SiteContact
{
    public const DEFAULT_PHONE = '01227280574';

    public const DEFAULT_ADDRESS = '10 English Church Street, Stanley, Alexandria, Egypt';

    public static function phone(): string
    {
        $stored = trim((string) (Setting::groupValues('platform')['support_phone'] ?? ''));

        return $stored !== '' ? $stored : self::DEFAULT_PHONE;
    }

    public static function address(): string
    {
        $stored = trim((string) (Setting::groupValues('platform')['support_address'] ?? ''));

        return $stored !== '' ? $stored : self::DEFAULT_ADDRESS;
    }

    public static function phoneHref(): string
    {
        $digits = preg_replace('/\D+/', '', self::phone()) ?: '';

        return $digits !== '' ? 'tel:'.$digits : '#';
    }

    public static function mapsHref(): string
    {
        return 'https://www.google.com/maps/search/?api=1&query='.rawurlencode(self::address());
    }
}
