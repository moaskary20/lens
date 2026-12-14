<?php

namespace Tests\Unit;

use App\Support\VendorNamePrivacy;
use PHPUnit\Framework\TestCase;

class VendorNamePrivacyTest extends TestCase
{
    public function test_mask_keeps_the_first_letter_of_the_first_and_last_name(): void
    {
        $this->assertSame('F•••• L••••', VendorNamePrivacy::mask('Fahad Studio Light'));
        $this->assertSame('N•••• S••••', VendorNamePrivacy::mask('Nile Loft Studio'));
        $this->assertSame('A•••• K••••', VendorNamePrivacy::mask('Ahmed Khaled'));
        $this->assertSame('M••••', VendorNamePrivacy::mask('Madonna'));
        $this->assertSame('C.', VendorNamePrivacy::mask('***'));
    }

    public function test_initials_use_the_first_and_last_name(): void
    {
        $this->assertSame('FL', VendorNamePrivacy::initials('Fahad Studio Light'));
        $this->assertSame('NS', VendorNamePrivacy::initials('Nile Loft Studio'));
        $this->assertSame('AK', VendorNamePrivacy::initials('Ahmed Khaled'));
        $this->assertSame('M', VendorNamePrivacy::initials('Madonna'));
    }
}
