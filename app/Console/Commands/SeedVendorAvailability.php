<?php

namespace App\Console\Commands;

use App\Support\VendorAvailabilitySeeder;
use Illuminate\Console\Command;

class SeedVendorAvailability extends Command
{
    protected $signature = 'lens:seed-vendor-availability
                            {--days=30 : How many days ahead to open}
                            {--force : Also fill vendors that already have open slots}';

    protected $description = 'Create open available times for every active vendor calendar';

    public function handle(): int
    {
        $days = max(1, (int) $this->option('days'));
        $onlyMissing = ! $this->option('force');

        $result = VendorAvailabilitySeeder::seedAll($days, $onlyMissing);

        $this->info(sprintf(
            'Vendors %d · created %d open slots · skipped %d',
            $result['vendors'],
            $result['created'],
            $result['skipped'],
        ));

        return self::SUCCESS;
    }
}
