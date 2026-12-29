<?php

namespace Tests\Feature;

use App\Filament\Pages\BackupSettings;
use App\Models\Setting;
use App\Models\User;
use App\Support\DatabaseBackup;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Livewire\Livewire;
use PDO;
use Tests\TestCase;

class DatabaseBackupTest extends TestCase
{
    use RefreshDatabase;

    /** @var list<string> */
    protected array $tempFiles = [];

    protected function setUp(): void
    {
        parent::setUp();
        $this->cleanBackupDirectory();
    }

    protected function tearDown(): void
    {
        $this->cleanBackupDirectory();
        foreach ($this->tempFiles as $file) {
            if (is_file($file)) {
                @unlink($file);
            }
        }
        parent::tearDown();
    }

    protected function cleanBackupDirectory(): void
    {
        $dir = storage_path('app/private/backups');
        if (File::isDirectory($dir)) {
            foreach (File::files($dir) as $file) {
                File::delete($file->getPathname());
            }
        }
    }

    protected function createTempSqliteConnection(): string
    {
        $path = tempnam(sys_get_temp_dir(), 'lens_backup_test_').'.sqlite';
        $this->tempFiles[] = $path;
        $this->tempFiles[] = $path.'.restore_tmp';

        $pdo = new PDO('sqlite:'.$path);
        $pdo->exec('CREATE TABLE items (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL)');
        $pdo->exec("INSERT INTO items (name) VALUES ('original-row')");
        unset($pdo);

        Config::set('database.connections.backup_test_sqlite', [
            'driver' => 'sqlite',
            'database' => $path,
            'prefix' => '',
            'foreign_key_constraints' => true,
        ]);

        return $path;
    }

    public function test_admin_can_open_backup_page_and_save_schedule_settings(): void
    {
        $admin = User::factory()->create([
            'role' => 'admin',
            'is_active' => true,
        ]);

        $this->actingAs($admin)
            ->get(BackupSettings::getUrl())
            ->assertOk()
            ->assertSee('Database backup')
            ->assertSee('Automatic backup schedule')
            ->assertSee('Available backups');

        Livewire::actingAs($admin)
            ->test(BackupSettings::class)
            ->fillForm([
                'enabled' => true,
                'frequency' => DatabaseBackup::FREQUENCY_CUSTOM_HOURS,
                'custom_interval_hours' => 8,
                'run_time' => '04:00',
                'retention_count' => 10,
            ])
            ->call('save')
            ->assertHasNoFormErrors();

        $saved = DatabaseBackup::settings();
        $this->assertTrue($saved['enabled']);
        $this->assertSame(DatabaseBackup::FREQUENCY_CUSTOM_HOURS, $saved['frequency']);
        $this->assertSame(8, $saved['custom_interval_hours']);
        $this->assertSame(10, $saved['retention_count']);
    }

    public function test_client_cannot_access_backup_page_or_download_route(): void
    {
        $client = User::factory()->create([
            'role' => 'client',
            'is_active' => true,
        ]);

        $this->actingAs($client)
            ->get(BackupSettings::getUrl())
            ->assertForbidden();

        $this->actingAs($client)
            ->get('/admin/backups/lens-backup-2026-12-29_00-00-00-manual-abc123.sql.gz/download')
            ->assertForbidden();
    }

    public function test_sqlite_backup_download_restore_and_pre_restore_snapshot(): void
    {
        $admin = User::factory()->create([
            'role' => 'admin',
            'is_active' => true,
        ]);

        $this->createTempSqliteConnection();

        $backup = DatabaseBackup::create('manual', 'backup_test_sqlite');
        $this->assertFileExists($backup['path']);
        $this->assertStringEndsWith('.sqlite.gz', $backup['filename']);

        // Admin can download the generated backup archive
        $this->actingAs($admin)
            ->get(route('admin.backups.download', ['filename' => $backup['filename']]))
            ->assertOk()
            ->assertDownload($backup['filename']);

        // Mutate the SQLite database after the backup
        DB::connection('backup_test_sqlite')->table('items')->insert(['name' => 'added-after-backup']);
        $this->assertSame(2, DB::connection('backup_test_sqlite')->table('items')->count());

        // Restore directly from the backup
        $result = DatabaseBackup::restore($backup['filename'], 'backup_test_sqlite');
        $this->assertSame($backup['filename'], $result['restored']);
        $this->assertNotNull($result['safety_backup']);
        $this->assertStringContainsString('-pre_restore-', (string) $result['safety_backup']);

        // Verify original data is back and mutated row is gone
        $names = DB::connection('backup_test_sqlite')->table('items')->pluck('name')->all();
        $this->assertSame(['original-row'], $names);

        // Delete the backup cleanly
        DatabaseBackup::delete($backup['filename']);
        $this->assertFileDoesNotExist($backup['path']);
    }

    public function test_schedule_due_logic_and_retention_pruning(): void
    {
        $this->createTempSqliteConnection();

        DatabaseBackup::saveSettings([
            'enabled' => false,
            'frequency' => DatabaseBackup::FREQUENCY_HOURLY,
            'retention_count' => 2,
        ]);
        $this->assertFalse(DatabaseBackup::isDue());

        DatabaseBackup::saveSettings([
            'enabled' => true,
            'frequency' => DatabaseBackup::FREQUENCY_CUSTOM_HOURS,
            'custom_interval_hours' => 6,
            'retention_count' => 2,
        ]);
        $now = Carbon::parse('2026-12-29 12:00:00');
        $this->assertTrue(DatabaseBackup::isDue($now));

        Setting::setValue('backup.last_run_at', $now->copy()->subHours(3)->toIso8601String());
        $this->assertFalse(DatabaseBackup::isDue($now));

        Setting::setValue('backup.last_run_at', $now->copy()->subHours(6)->toIso8601String());
        $this->assertTrue(DatabaseBackup::isDue($now));

        // Retention count of 2 prunes older archives automatically
        DatabaseBackup::create('manual', 'backup_test_sqlite');
        DatabaseBackup::create('manual', 'backup_test_sqlite');
        DatabaseBackup::create('manual', 'backup_test_sqlite');
        $this->assertCount(2, DatabaseBackup::list());
    }

    public function test_scheduled_artisan_command_respects_enabled_setting(): void
    {
        DatabaseBackup::saveSettings(['enabled' => false]);

        $this->artisan('lens:backup-database', ['--scheduled' => true])
            ->assertSuccessful();

        $this->assertCount(0, DatabaseBackup::list());
    }
}
