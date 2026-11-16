<?php

namespace App\Support;

use App\Models\Vendor;

class VendorNotifier
{
    /**
     * @param  array<string, mixed>  $data
     */
    public static function send(?Vendor $vendor, string $title, string $body, string $event = LensNotifier::BOOKING_STATUS, array $data = []): void
    {
        LensNotifier::vendor($vendor, $event, $title, $body, $data);
    }
}
