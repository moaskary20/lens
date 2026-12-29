<?php

namespace App\Filament\Pages;

use App\Support\DatabaseBackup;
use App\Support\Roles;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Components\View;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Illuminate\Support\Facades\Storage;
use UnitEnum;

class BackupSettings extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCircleStack;

    protected static ?string $navigationLabel = 'Backup';

    protected static ?string $title = 'Database backup';

    protected static string|UnitEnum|null $navigationGroup = 'Settings';

    protected static ?int $navigationSort = 5;

    /**
     * @var array<string, mixed>
     */
    public array $data = [];

    public static function canAccess(): bool
    {
        return Roles::staffCan(auth()->user(), 'manage_settings');
    }

    public static function shouldRegisterNavigation(): bool
    {
        return static::canAccess();
    }

    public function getSubheading(): ?string
    {
        return 'Create full database backups automatically on a schedule, download archives, or restore directly.';
    }

    public function mount(): void
    {
        $this->form->fill(DatabaseBackup::settings());
    }

    protected function getHeaderActions(): array
    {
        return [
            Action::make('createBackup')
                ->label('Create backup now')
                ->icon(Heroicon::OutlinedPlusCircle)
                ->color('primary')
                ->action(function (): void {
                    try {
                        $backup = DatabaseBackup::create('manual');
                        Notification::make()
                            ->title('Backup created')
                            ->body("{$backup['filename']} ({$backup['size_human']})")
                            ->success()
                            ->send();
                    } catch (\Throwable $exception) {
                        Notification::make()
                            ->title('Backup failed')
                            ->body($exception->getMessage())
                            ->danger()
                            ->send();
                    }
                }),
            Action::make('uploadRestore')
                ->label('Upload & restore')
                ->icon(Heroicon::OutlinedArrowUpTray)
                ->color('warning')
                ->requiresConfirmation()
                ->modalHeading('Upload and restore database backup')
                ->modalDescription('Uploading a backup will replace the current database. A safety pre-restore backup will be created automatically first.')
                ->modalSubmitActionLabel('Restore uploaded backup')
                ->form([
                    FileUpload::make('backup_file')
                        ->label('Backup file (.sql, .sql.gz, .sqlite, .sqlite.gz)')
                        ->disk('local')
                        ->directory('backup-uploads')
                        ->preserveFilenames()
                        ->maxSize(512000)
                        ->required(),
                ])
                ->action(function (array $data): void {
                    $storedPath = (string) ($data['backup_file'] ?? '');
                    if ($storedPath === '' || ! Storage::disk('local')->exists($storedPath)) {
                        Notification::make()->title('Uploaded file not found')->danger()->send();

                        return;
                    }

                    $fullPath = Storage::disk('local')->path($storedPath);

                    try {
                        $saved = DatabaseBackup::storeUploaded($fullPath, basename($storedPath));
                        $result = DatabaseBackup::restore($saved['filename']);
                        $this->form->fill(DatabaseBackup::settings());

                        $body = "Restored from {$result['restored']}.";
                        if ($result['safety_backup']) {
                            $body .= " Safety snapshot: {$result['safety_backup']}";
                        }

                        Notification::make()
                            ->title('Database restored')
                            ->body($body)
                            ->success()
                            ->send();
                    } catch (\Throwable $exception) {
                        Notification::make()
                            ->title('Restore failed')
                            ->body($exception->getMessage())
                            ->danger()
                            ->send();
                    } finally {
                        Storage::disk('local')->delete($storedPath);
                    }
                }),
        ];
    }

    public function form(Schema $schema): Schema
    {
        return $schema
            ->components([
                Section::make('Automatic backup schedule')
                    ->description('Configure how often Lens creates a full compressed database backup automatically and how many archives to keep.')
                    ->schema([
                        Toggle::make('enabled')
                            ->label('Enable automatic backups')
                            ->live()
                            ->helperText('When enabled, the server scheduler automatically creates a full database backup at the interval below.')
                            ->columnSpanFull(),
                        Select::make('frequency')
                            ->label('Backup frequency')
                            ->options(DatabaseBackup::frequencyOptions())
                            ->required()
                            ->live()
                            ->helperText('Choose how often automatic backups run.'),
                        TextInput::make('custom_interval_hours')
                            ->label('Custom interval')
                            ->numeric()
                            ->minValue(1)
                            ->maxValue(720)
                            ->suffix('hours')
                            ->required(fn (Get $get): bool => $get('frequency') === DatabaseBackup::FREQUENCY_CUSTOM_HOURS)
                            ->visible(fn (Get $get): bool => $get('frequency') === DatabaseBackup::FREQUENCY_CUSTOM_HOURS)
                            ->helperText('Run an automatic backup every N hours (1 to 720).'),
                        Select::make('run_time')
                            ->label('Run time')
                            ->options(DatabaseBackup::runTimeOptions())
                            ->required(fn (Get $get): bool => in_array($get('frequency'), [
                                DatabaseBackup::FREQUENCY_DAILY,
                                DatabaseBackup::FREQUENCY_WEEKLY,
                                DatabaseBackup::FREQUENCY_MONTHLY,
                            ], true))
                            ->visible(fn (Get $get): bool => in_array($get('frequency'), [
                                DatabaseBackup::FREQUENCY_DAILY,
                                DatabaseBackup::FREQUENCY_WEEKLY,
                                DatabaseBackup::FREQUENCY_MONTHLY,
                            ], true))
                            ->helperText('Server time when daily, weekly, or monthly backups run.'),
                        TextInput::make('retention_count')
                            ->label('Keep last backups')
                            ->numeric()
                            ->minValue(1)
                            ->maxValue(200)
                            ->suffix('backups')
                            ->required()
                            ->helperText('Older backups beyond this count are automatically removed.'),
                    ])
                    ->columns(2),
            ])
            ->statePath('data');
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('save')
                ->footer([
                    Actions::make([
                        Action::make('save')
                            ->label('Save backup settings')
                            ->submit('save'),
                    ]),
                ]),
            Section::make('Available backups')
                ->description('Download any backup archive to your device or restore the database directly. Restoring automatically creates a pre-restore safety snapshot first.')
                ->schema([
                    View::make('filament.pages.backup-list'),
                ]),
        ]);
    }

    public function save(): void
    {
        DatabaseBackup::saveSettings($this->form->getState());
        $this->form->fill(DatabaseBackup::settings());

        Notification::make()
            ->title('Backup settings saved')
            ->success()
            ->send();
    }

    public function restoreBackupAction(): Action
    {
        return Action::make('restoreBackup')
            ->label('Restore')
            ->color('warning')
            ->requiresConfirmation()
            ->modalHeading('Restore database from backup?')
            ->modalDescription(function (array $arguments): string {
                $filename = (string) ($arguments['filename'] ?? '');

                return "This will replace the current database with {$filename}. A safety pre-restore backup will be created automatically before restoring.";
            })
            ->modalSubmitActionLabel('Yes, restore database')
            ->action(function (array $arguments): void {
                $filename = (string) ($arguments['filename'] ?? '');

                try {
                    $result = DatabaseBackup::restore($filename);
                    $this->form->fill(DatabaseBackup::settings());

                    $body = "Restored {$result['restored']}.";
                    if ($result['safety_backup']) {
                        $body .= " Safety snapshot saved: {$result['safety_backup']}";
                    }

                    Notification::make()
                        ->title('Database restored successfully')
                        ->body($body)
                        ->success()
                        ->send();
                } catch (\Throwable $exception) {
                    Notification::make()
                        ->title('Restore failed')
                        ->body($exception->getMessage())
                        ->danger()
                        ->send();
                }
            });
    }

    public function deleteBackupAction(): Action
    {
        return Action::make('deleteBackup')
            ->label('Delete')
            ->color('danger')
            ->requiresConfirmation()
            ->modalHeading('Delete backup archive?')
            ->modalDescription(function (array $arguments): string {
                $filename = (string) ($arguments['filename'] ?? '');

                return "Permanently delete {$filename} from the server?";
            })
            ->modalSubmitActionLabel('Delete backup')
            ->action(function (array $arguments): void {
                $filename = (string) ($arguments['filename'] ?? '');

                try {
                    DatabaseBackup::delete($filename);
                    Notification::make()
                        ->title('Backup deleted')
                        ->body($filename)
                        ->success()
                        ->send();
                } catch (\Throwable $exception) {
                    Notification::make()
                        ->title('Could not delete backup')
                        ->body($exception->getMessage())
                        ->danger()
                        ->send();
                }
            });
    }

    /**
     * @return list<array{filename: string, path: string, size_bytes: int, size_human: string, type: string, driver: string, created_at: string}>
     */
    public function getBackups(): array
    {
        return DatabaseBackup::list();
    }

    /**
     * @return array<string, mixed>
     */
    public function getBackupSummary(): array
    {
        $backups = $this->getBackups();
        $settings = DatabaseBackup::settings();
        $totalBytes = array_sum(array_column($backups, 'size_bytes'));

        return [
            'count' => count($backups),
            'total_size' => DatabaseBackup::humanSize($totalBytes),
            'enabled' => (bool) $settings['enabled'],
            'frequency_label' => DatabaseBackup::frequencyOptions()[$settings['frequency']] ?? $settings['frequency'],
            'last_run_at' => $settings['last_run_at'],
        ];
    }
}
