<?php

namespace App\Console\Commands;

use App\Support\DatabaseBackup;
use Illuminate\Console\Command;

class BackupDatabase extends Command
{
    protected $signature = 'lens:backup-database
        {--scheduled : Only run if automatic backups are enabled and due}
        {--type=manual : Backup label (manual or auto)}';

    protected $description = 'Create a full compressed backup of the Lens database.';

    public function handle(): int
    {
        $scheduled = (bool) $this->option('scheduled');
        if ($scheduled && ! DatabaseBackup::isDue()) {
            return self::SUCCESS;
        }

        $type = $scheduled ? 'auto' : (string) ($this->option('type') ?: 'manual');

        try {
            $backup = DatabaseBackup::create($type);
        } catch (\Throwable $exception) {
            $this->error($exception->getMessage());

            return self::FAILURE;
        }

        $this->info("Created backup {$backup['filename']} ({$backup['size_human']}).");

        return self::SUCCESS;
    }
}
