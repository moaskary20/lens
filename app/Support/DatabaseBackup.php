<?php

namespace App\Support;

use App\Models\Setting;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use InvalidArgumentException;
use RuntimeException;
use Symfony\Component\Process\Process;

class DatabaseBackup
{
    public const FREQUENCY_HOURLY = 'hourly';

    public const FREQUENCY_EVERY_6_HOURS = 'every_6_hours';

    public const FREQUENCY_EVERY_12_HOURS = 'every_12_hours';

    public const FREQUENCY_DAILY = 'daily';

    public const FREQUENCY_WEEKLY = 'weekly';

    public const FREQUENCY_MONTHLY = 'monthly';

    public const FREQUENCY_CUSTOM_HOURS = 'custom_hours';

    /**
     * @return array<string, string>
     */
    public static function frequencyOptions(): array
    {
        return [
            self::FREQUENCY_HOURLY => 'Every hour',
            self::FREQUENCY_EVERY_6_HOURS => 'Every 6 hours',
            self::FREQUENCY_EVERY_12_HOURS => 'Every 12 hours',
            self::FREQUENCY_DAILY => 'Daily',
            self::FREQUENCY_WEEKLY => 'Weekly (Sundays)',
            self::FREQUENCY_MONTHLY => 'Monthly (1st of month)',
            self::FREQUENCY_CUSTOM_HOURS => 'Custom interval (hours)',
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function runTimeOptions(): array
    {
        $options = [];
        for ($hour = 0; $hour < 24; $hour++) {
            $value = sprintf('%02d:00', $hour);
            $options[$value] = $value;
        }

        return $options;
    }

    /**
     * @return array<string, mixed>
     */
    public static function defaults(): array
    {
        return [
            'enabled' => false,
            'frequency' => self::FREQUENCY_DAILY,
            'custom_interval_hours' => 24,
            'run_time' => '03:00',
            'retention_count' => 14,
            'last_run_at' => null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function settings(): array
    {
        $saved = Setting::groupValues('backup');
        $merged = array_merge(self::defaults(), $saved);

        $merged['enabled'] = (bool) $merged['enabled'];
        $merged['frequency'] = array_key_exists((string) $merged['frequency'], self::frequencyOptions())
            ? (string) $merged['frequency']
            : self::FREQUENCY_DAILY;
        $merged['custom_interval_hours'] = max(1, min(720, (int) ($merged['custom_interval_hours'] ?: 24)));
        $merged['run_time'] = preg_match('/^\d{2}:\d{2}$/', (string) $merged['run_time'])
            ? (string) $merged['run_time']
            : '03:00';
        $merged['retention_count'] = max(1, min(200, (int) ($merged['retention_count'] ?: 14)));

        return $merged;
    }

    /**
     * @param  array<string, mixed>  $values
     */
    public static function saveSettings(array $values): void
    {
        $current = self::settings();
        $frequency = (string) ($values['frequency'] ?? $current['frequency']);
        if (! array_key_exists($frequency, self::frequencyOptions())) {
            $frequency = self::FREQUENCY_DAILY;
        }

        $runTime = (string) ($values['run_time'] ?? $current['run_time']);
        if (! preg_match('/^\d{2}:\d{2}$/', $runTime)) {
            $runTime = '03:00';
        }

        Setting::setGroupValues('backup', [
            'enabled' => (bool) ($values['enabled'] ?? false),
            'frequency' => $frequency,
            'custom_interval_hours' => max(1, min(720, (int) ($values['custom_interval_hours'] ?? $current['custom_interval_hours']))),
            'run_time' => $runTime,
            'retention_count' => max(1, min(200, (int) ($values['retention_count'] ?? $current['retention_count']))),
        ]);
    }

    public static function backupDirectory(): string
    {
        $dir = storage_path('app/private/backups');
        if (! File::isDirectory($dir)) {
            File::makeDirectory($dir, 0750, true);
        }

        return $dir;
    }

    public static function isDue(?Carbon $now = null): bool
    {
        $settings = self::settings();
        if (! $settings['enabled']) {
            return false;
        }

        $now ??= now();
        $lastRun = filled($settings['last_run_at'])
            ? Carbon::parse((string) $settings['last_run_at'])
            : null;
        $runTime = (string) $settings['run_time'];
        $currentTime = $now->format('H:i');

        return match ($settings['frequency']) {
            self::FREQUENCY_HOURLY => $lastRun === null || $lastRun->diffInMinutes($now) >= 60,
            self::FREQUENCY_EVERY_6_HOURS => $lastRun === null || $lastRun->diffInMinutes($now) >= 360,
            self::FREQUENCY_EVERY_12_HOURS => $lastRun === null || $lastRun->diffInMinutes($now) >= 720,
            self::FREQUENCY_CUSTOM_HOURS => $lastRun === null
                || $lastRun->diffInMinutes($now) >= ((int) $settings['custom_interval_hours'] * 60),
            self::FREQUENCY_DAILY => $currentTime >= $runTime
                && ($lastRun === null || ! $lastRun->isSameDay($now)),
            self::FREQUENCY_WEEKLY => $now->dayOfWeek === Carbon::SUNDAY
                && $currentTime >= $runTime
                && ($lastRun === null || ! $lastRun->isSameDay($now)),
            self::FREQUENCY_MONTHLY => $now->day === 1
                && $currentTime >= $runTime
                && ($lastRun === null || ! $lastRun->isSameDay($now)),
            default => false,
        };
    }

    /**
     * Create a full database backup file and prune old backups past retention.
     *
     * @return array{filename: string, path: string, size_bytes: int, size_human: string, type: string, driver: string, created_at: string}
     */
    public static function create(string $type = 'manual', ?string $connection = null): array
    {
        $type = in_array($type, ['manual', 'auto', 'pre_restore', 'uploaded'], true) ? $type : 'manual';
        $connectionName = $connection ?: (string) config('database.default');
        $config = config("database.connections.{$connectionName}");
        if (! is_array($config)) {
            throw new RuntimeException("Database connection [{$connectionName}] is not configured.");
        }

        $driver = (string) ($config['driver'] ?? '');
        $dir = self::backupDirectory();
        $stamp = now()->format('Y-m-d_H-i-s');
        $suffix = substr(bin2hex(random_bytes(3)), 0, 6);

        if (in_array($driver, ['mysql', 'mariadb'], true)) {
            $filename = "lens-backup-{$stamp}-{$type}-{$suffix}.sql.gz";
            $target = $dir.DIRECTORY_SEPARATOR.$filename;
            self::dumpMysql($config, $target);
        } elseif ($driver === 'sqlite') {
            $filename = "lens-backup-{$stamp}-{$type}-{$suffix}.sqlite.gz";
            $target = $dir.DIRECTORY_SEPARATOR.$filename;
            self::dumpSqlite($config, $target);
        } else {
            throw new RuntimeException("Database driver [{$driver}] is not supported for backups.");
        }

        if ($type === 'auto') {
            Setting::setValue('backup.last_run_at', now()->toIso8601String());
        }

        if ($type !== 'pre_restore') {
            self::pruneOldBackups($filename);
        }

        return self::describeFile($target);
    }

    /**
     * Restore the database from an existing backup file in backupDirectory().
     * Automatically takes a safety pre-restore backup before applying changes.
     *
     * @return array{restored: string, safety_backup: string|null}
     */
    public static function restore(string $filename, ?string $connection = null, bool $createSafetyBackup = true): array
    {
        $path = self::resolvePath($filename);
        if (! is_file($path)) {
            throw new RuntimeException('Backup file not found.');
        }

        $connectionName = $connection ?: (string) config('database.default');
        $config = config("database.connections.{$connectionName}");
        if (! is_array($config)) {
            throw new RuntimeException("Database connection [{$connectionName}] is not configured.");
        }

        $driver = (string) ($config['driver'] ?? '');
        $lower = strtolower($filename);

        if (in_array($driver, ['mysql', 'mariadb'], true) && ! str_ends_with($lower, '.sql') && ! str_ends_with($lower, '.sql.gz')) {
            throw new RuntimeException('MySQL restore requires a .sql or .sql.gz backup file.');
        }
        if ($driver === 'sqlite' && ! str_ends_with($lower, '.sqlite') && ! str_ends_with($lower, '.sqlite.gz')) {
            throw new RuntimeException('SQLite restore requires a .sqlite or .sqlite.gz backup file.');
        }

        $safety = null;
        if ($createSafetyBackup) {
            try {
                $safetyInfo = self::create('pre_restore', $connectionName);
                $safety = $safetyInfo['filename'];
            } catch (\Throwable) {
                $safety = null;
            }
        }

        if (in_array($driver, ['mysql', 'mariadb'], true)) {
            self::restoreMysql($config, $path);
        } elseif ($driver === 'sqlite') {
            self::restoreSqlite($config, $connectionName, $path);
        } else {
            throw new RuntimeException("Database driver [{$driver}] is not supported for restore.");
        }

        DB::purge($connectionName);
        DB::reconnect($connectionName);
        Cache::flush();

        return [
            'restored' => basename($path),
            'safety_backup' => $safety,
        ];
    }

    /**
     * Store an uploaded backup file in the private backups directory and return its descriptor.
     *
     * @return array{filename: string, path: string, size_bytes: int, size_human: string, type: string, driver: string, created_at: string}
     */
    public static function storeUploaded(string $sourcePath, string $originalName): array
    {
        if (! is_file($sourcePath)) {
            throw new RuntimeException('Uploaded backup file could not be read.');
        }

        $lower = strtolower($originalName);
        $ext = match (true) {
            str_ends_with($lower, '.sql.gz') => 'sql.gz',
            str_ends_with($lower, '.sql') => 'sql',
            str_ends_with($lower, '.sqlite.gz') => 'sqlite.gz',
            str_ends_with($lower, '.sqlite') => 'sqlite',
            default => throw new InvalidArgumentException('Upload a .sql, .sql.gz, .sqlite, or .sqlite.gz backup file.'),
        };

        $stamp = now()->format('Y-m-d_H-i-s');
        $suffix = substr(bin2hex(random_bytes(3)), 0, 6);
        $filename = "lens-backup-{$stamp}-uploaded-{$suffix}.{$ext}";
        $target = self::backupDirectory().DIRECTORY_SEPARATOR.$filename;

        if (! copy($sourcePath, $target)) {
            throw new RuntimeException('Could not store uploaded backup file.');
        }

        return self::describeFile($target);
    }

    /**
     * @return list<array{filename: string, path: string, size_bytes: int, size_human: string, type: string, driver: string, created_at: string}>
     */
    public static function list(): array
    {
        $dir = self::backupDirectory();
        $items = [];

        foreach (File::files($dir) as $file) {
            $name = $file->getFilename();
            if (! self::isValidFilename($name)) {
                continue;
            }
            $items[] = self::describeFile($file->getPathname());
        }

        usort($items, function (array $a, array $b): int {
            $byTime = strcmp($b['created_at'], $a['created_at']);

            return $byTime !== 0 ? $byTime : strcmp($b['filename'], $a['filename']);
        });

        return $items;
    }

    public static function delete(string $filename): void
    {
        $path = self::resolvePath($filename);
        if (is_file($path)) {
            File::delete($path);
        }
    }

    public static function resolvePath(string $filename): string
    {
        if (! self::isValidFilename($filename)) {
            throw new InvalidArgumentException('Invalid backup filename.');
        }

        $dir = realpath(self::backupDirectory()) ?: self::backupDirectory();
        $candidate = $dir.DIRECTORY_SEPARATOR.$filename;
        $resolvedDir = dirname($candidate);

        if ($resolvedDir !== $dir) {
            throw new InvalidArgumentException('Invalid backup path.');
        }

        return $candidate;
    }

    public static function isValidFilename(string $filename): bool
    {
        if ($filename === '' || str_contains($filename, '..') || str_contains($filename, '/') || str_contains($filename, '\\')) {
            return false;
        }

        return (bool) preg_match('/^[A-Za-z0-9._-]+\.(sql\.gz|sql|sqlite\.gz|sqlite)$/i', $filename);
    }

    public static function humanSize(int $bytes): string
    {
        if ($bytes < 1024) {
            return $bytes.' B';
        }
        $units = ['KB', 'MB', 'GB'];
        $size = $bytes / 1024;
        foreach ($units as $unit) {
            if ($size < 1024 || $unit === 'GB') {
                return number_format($size, $size >= 100 ? 0 : 2).' '.$unit;
            }
            $size /= 1024;
        }

        return $bytes.' B';
    }

    /**
     * @return array{filename: string, path: string, size_bytes: int, size_human: string, type: string, driver: string, created_at: string}
     */
    protected static function describeFile(string $path): array
    {
        $filename = basename($path);
        $size = is_file($path) ? (int) filesize($path) : 0;
        $mtime = is_file($path) ? (int) filemtime($path) : time();
        $lower = strtolower($filename);

        $type = match (true) {
            str_contains($lower, '-auto-') => 'auto',
            str_contains($lower, '-pre_restore-') => 'pre_restore',
            str_contains($lower, '-uploaded-') => 'uploaded',
            default => 'manual',
        };

        $driver = str_contains($lower, '.sqlite') ? 'sqlite' : 'mysql';

        return [
            'filename' => $filename,
            'path' => $path,
            'size_bytes' => $size,
            'size_human' => self::humanSize($size),
            'type' => $type,
            'driver' => $driver,
            'created_at' => Carbon::createFromTimestamp($mtime)->toDateTimeString(),
        ];
    }

    protected static function pruneOldBackups(?string $keepFilename = null): void
    {
        $limit = (int) self::settings()['retention_count'];
        $backups = self::list();
        if (count($backups) <= $limit) {
            return;
        }

        $hasKeep = $keepFilename !== null && collect($backups)->contains('filename', $keepFilename);
        $otherLimit = $hasKeep ? max(0, $limit - 1) : $limit;
        $keptOthers = 0;

        foreach ($backups as $item) {
            if ($hasKeep && $item['filename'] === $keepFilename) {
                continue;
            }
            if ($keptOthers < $otherLimit) {
                $keptOthers++;
                continue;
            }
            if (is_file($item['path'])) {
                File::delete($item['path']);
            }
        }
    }

    /**
     * @param  array<string, mixed>  $config
     */
    protected static function dumpMysql(array $config, string $targetPath): void
    {
        $args = [
            'mysqldump',
            '--single-transaction',
            '--quick',
            '--no-tablespaces',
            '--routines',
            '--triggers',
            '--add-drop-table',
            '--default-character-set=utf8mb4',
        ];

        $host = (string) ($config['host'] ?? '127.0.0.1');
        $port = (string) ($config['port'] ?? '3306');
        $socket = (string) ($config['unix_socket'] ?? '');
        $username = (string) ($config['username'] ?? '');
        $database = (string) ($config['database'] ?? '');

        if ($socket !== '') {
            $args[] = '--socket='.$socket;
        } else {
            $args[] = '--host='.$host;
            $args[] = '--port='.$port;
        }
        if ($username !== '') {
            $args[] = '--user='.$username;
        }
        $args[] = $database;

        $env = array_merge($_ENV, [
            'MYSQL_PWD' => (string) ($config['password'] ?? ''),
        ]);

        $tempPath = $targetPath.'.part';
        $gz = gzopen($tempPath, 'wb6');
        if ($gz === false) {
            throw new RuntimeException('Could not open backup archive for writing.');
        }

        $stderr = '';
        try {
            $process = new Process($args, null, $env, null, 600);
            $process->run(function (string $type, string $buffer) use ($gz, &$stderr): void {
                if ($type === Process::OUT) {
                    gzwrite($gz, $buffer);
                } else {
                    $stderr .= $buffer;
                }
            });
            gzclose($gz);
            $gz = null;

            if (! $process->isSuccessful()) {
                @unlink($tempPath);
                throw new RuntimeException('Database dump failed: '.trim($stderr ?: $process->getErrorOutput()));
            }

            if (! is_file($tempPath) || (int) filesize($tempPath) < 20) {
                @unlink($tempPath);
                throw new RuntimeException('Database dump produced an empty archive.');
            }

            if (! rename($tempPath, $targetPath)) {
                @unlink($tempPath);
                throw new RuntimeException('Could not finalize backup archive.');
            }
        } finally {
            if (is_resource($gz)) {
                gzclose($gz);
            }
            if (is_file($tempPath)) {
                @unlink($tempPath);
            }
        }
    }

    /**
     * @param  array<string, mixed>  $config
     */
    protected static function restoreMysql(array $config, string $backupPath): void
    {
        $sqlPath = $backupPath;
        $cleanupTemp = false;

        if (str_ends_with(strtolower($backupPath), '.gz')) {
            $sqlPath = tempnam(sys_get_temp_dir(), 'lens_restore_');
            if ($sqlPath === false) {
                throw new RuntimeException('Could not create temporary restore file.');
            }
            $cleanupTemp = true;
            self::decompressGzip($backupPath, $sqlPath);
        }

        try {
            if (! is_file($sqlPath) || (int) filesize($sqlPath) === 0) {
                throw new RuntimeException('Backup file is empty or corrupted.');
            }

            $args = [
                'mysql',
                '--default-character-set=utf8mb4',
            ];

            $host = (string) ($config['host'] ?? '127.0.0.1');
            $port = (string) ($config['port'] ?? '3306');
            $socket = (string) ($config['unix_socket'] ?? '');
            $username = (string) ($config['username'] ?? '');
            $database = (string) ($config['database'] ?? '');

            if ($socket !== '') {
                $args[] = '--socket='.$socket;
            } else {
                $args[] = '--host='.$host;
                $args[] = '--port='.$port;
            }
            if ($username !== '') {
                $args[] = '--user='.$username;
            }
            $args[] = $database;

            $env = array_merge($_ENV, [
                'MYSQL_PWD' => (string) ($config['password'] ?? ''),
            ]);

            $stream = fopen($sqlPath, 'rb');
            if ($stream === false) {
                throw new RuntimeException('Could not open SQL file for restore.');
            }

            try {
                $process = new Process($args, null, $env, $stream, 600);
                $process->run();
                if (! $process->isSuccessful()) {
                    throw new RuntimeException('Database restore failed: '.trim($process->getErrorOutput()));
                }
            } finally {
                fclose($stream);
            }
        } finally {
            if ($cleanupTemp && is_file($sqlPath)) {
                @unlink($sqlPath);
            }
        }
    }

    /**
     * @param  array<string, mixed>  $config
     */
    protected static function dumpSqlite(array $config, string $targetPath): void
    {
        $dbPath = (string) ($config['database'] ?? '');
        if ($dbPath === '' || $dbPath === ':memory:' || ! is_file($dbPath)) {
            throw new RuntimeException('SQLite database file is not available for file-based backup.');
        }

        $tempPath = $targetPath.'.part';
        $in = fopen($dbPath, 'rb');
        $gz = gzopen($tempPath, 'wb6');
        if ($in === false || $gz === false) {
            if (is_resource($in)) {
                fclose($in);
            }
            if (is_resource($gz)) {
                gzclose($gz);
            }
            throw new RuntimeException('Could not read SQLite database or write backup archive.');
        }

        try {
            while (! feof($in)) {
                $chunk = fread($in, 65536);
                if ($chunk !== false && $chunk !== '') {
                    gzwrite($gz, $chunk);
                }
            }
        } finally {
            fclose($in);
            gzclose($gz);
        }

        if (! rename($tempPath, $targetPath)) {
            @unlink($tempPath);
            throw new RuntimeException('Could not finalize SQLite backup archive.');
        }
    }

    /**
     * @param  array<string, mixed>  $config
     */
    protected static function restoreSqlite(array $config, string $connectionName, string $backupPath): void
    {
        $dbPath = (string) ($config['database'] ?? '');
        if ($dbPath === '' || $dbPath === ':memory:') {
            throw new RuntimeException('Cannot restore into an in-memory SQLite database.');
        }

        $tempPath = $dbPath.'.restore_tmp';
        try {
            if (str_ends_with(strtolower($backupPath), '.gz')) {
                self::decompressGzip($backupPath, $tempPath);
            } else {
                if (! copy($backupPath, $tempPath)) {
                    throw new RuntimeException('Could not copy SQLite backup file.');
                }
            }

            $header = file_get_contents($tempPath, false, null, 0, 16);
            if ($header !== "SQLite format 3\0") {
                throw new RuntimeException('Backup file is not a valid SQLite database.');
            }

            DB::purge($connectionName);

            if (! rename($tempPath, $dbPath)) {
                throw new RuntimeException('Could not replace SQLite database file.');
            }
        } finally {
            if (is_file($tempPath)) {
                @unlink($tempPath);
            }
        }
    }

    protected static function decompressGzip(string $sourcePath, string $destPath): void
    {
        $gz = @gzopen($sourcePath, 'rb');
        if ($gz === false) {
            throw new RuntimeException('Could not open gzip backup archive.');
        }
        $out = fopen($destPath, 'wb');
        if ($out === false) {
            gzclose($gz);
            throw new RuntimeException('Could not write decompressed backup file.');
        }

        try {
            while (! gzeof($gz)) {
                $chunk = gzread($gz, 65536);
                if ($chunk === false) {
                    throw new RuntimeException('Backup archive is corrupted.');
                }
                if ($chunk !== '') {
                    fwrite($out, $chunk);
                }
            }
        } finally {
            gzclose($gz);
            fclose($out);
        }
    }
}
