<?php

namespace App\Filament\Resources;

use App\Filament\Concerns\HasOptionalFeature;
use App\Filament\Resources\WithdrawalRequestResource\Pages;
use App\Models\WithdrawalRequest;
use App\Services\WalletService;
use App\Support\Finance;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Placeholder;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use LogicException;
use UnitEnum;

class WithdrawalRequestResource extends Resource
{
    use HasOptionalFeature;

    protected static ?string $model = WithdrawalRequest::class;

    protected static ?string $featureKey = 'wallets';

    protected static ?string $staffCapability = 'manage_escrow';

    protected static ?string $navigationLabel = 'Withdrawals';

    protected static ?string $modelLabel = 'withdrawal request';

    protected static ?string $pluralModelLabel = 'withdrawal requests';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArrowUpTray;

    protected static string|UnitEnum|null $navigationGroup = 'Bookings & Finance';

    protected static ?int $navigationSort = 4;

    public static function getNavigationBadge(): ?string
    {
        $count = static::getModel()::query()->where('status', WithdrawalRequest::STATUS_PENDING)->count();

        return $count > 0 ? (string) $count : null;
    }

    public static function canCreate(): bool
    {
        return false;
    }

    /**
     * @return array<string, string>
     */
    public static function statuses(): array
    {
        return [
            WithdrawalRequest::STATUS_PENDING => 'Pending',
            WithdrawalRequest::STATUS_PAID => 'Paid',
            WithdrawalRequest::STATUS_REJECTED => 'Rejected',
        ];
    }

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Request')->schema([
                Placeholder::make('who')
                    ->label('User')
                    ->content(fn (?WithdrawalRequest $record): string => self::userLine($record)),
                TextInput::make('amount')->label('Amount')->prefix(Finance::currency())->disabled()->dehydrated(false),
                TextInput::make('destination_phone')->label('Destination phone')->disabled()->dehydrated(false),
                TextInput::make('destination_label')->label('Label')->disabled()->dehydrated(false),
                TextInput::make('method')->label('Method')->disabled()->dehydrated(false),
                TextInput::make('status')->label('Status')->disabled()->dehydrated(false),
                Textarea::make('admin_notes')->label('Admin notes')->rows(4)->columnSpanFull(),
            ])->columns(2),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('user.name')->label('User')->searchable()->wrap(),
                TextColumn::make('user.phone')->label('Account phone')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('user.role')->label('Role')->badge(),
                TextColumn::make('amount')->label('Amount')->money(Finance::currency()),
                TextColumn::make('destination_phone')->label('Destination')->searchable(),
                TextColumn::make('destination_label')->label('Label')->toggleable(),
                TextColumn::make('status')->label('Status')->badge()->color(fn (string $state): string => match ($state) {
                    WithdrawalRequest::STATUS_PAID => 'success',
                    WithdrawalRequest::STATUS_REJECTED => 'danger',
                    default => 'warning',
                }),
                TextColumn::make('created_at')->label('Requested')->since()->sortable(),
            ])
            ->filters([
                SelectFilter::make('status')->label('Status')->options(self::statuses()),
                SelectFilter::make('role')
                    ->label('Role')
                    ->options([
                        'client' => 'Client',
                        'vendor' => 'Vendor',
                    ])
                    ->query(function ($query, array $data) {
                        $role = $data['value'] ?? null;
                        if (! filled($role)) {
                            return $query;
                        }

                        return $query->whereHas('user', fn ($q) => $q->where('role', $role));
                    }),
            ])
            ->defaultSort('created_at', 'desc')
            ->recordActions([
                Action::make('approve')
                    ->label('Approve & mark paid')
                    ->icon(Heroicon::OutlinedCheck)
                    ->color('success')
                    ->visible(fn (WithdrawalRequest $record): bool => $record->isPending())
                    ->requiresConfirmation()
                    ->modalHeading('Approve withdrawal')
                    ->modalDescription(fn (WithdrawalRequest $record): string => 'Confirm you transferred '
                        .number_format((float) $record->amount, 2).' '.Finance::currency()
                        .' to '.$record->destination_phone.'.')
                    ->action(function (WithdrawalRequest $record): void {
                        try {
                            app(WalletService::class)->approveWithdrawal($record, auth()->user());
                            Notification::make()->title('Withdrawal marked as paid')->success()->send();
                        } catch (LogicException $exception) {
                            Notification::make()->title($exception->getMessage())->danger()->send();
                        }
                    }),
                Action::make('reject')
                    ->label('Reject')
                    ->icon(Heroicon::OutlinedXMark)
                    ->color('danger')
                    ->visible(fn (WithdrawalRequest $record): bool => $record->isPending())
                    ->form([
                        Textarea::make('admin_notes')
                            ->label('Rejection reason')
                            ->required()
                            ->rows(3),
                    ])
                    ->action(function (WithdrawalRequest $record, array $data): void {
                        try {
                            app(WalletService::class)->rejectWithdrawal(
                                $record,
                                (string) $data['admin_notes'],
                                auth()->user(),
                            );
                            Notification::make()->title('Withdrawal rejected — funds restored')->success()->send();
                        } catch (LogicException $exception) {
                            Notification::make()->title($exception->getMessage())->danger()->send();
                        }
                    }),
                EditAction::make(),
            ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListWithdrawalRequests::route('/'),
            'edit' => Pages\EditWithdrawalRequest::route('/{record}/edit'),
        ];
    }

    public static function userLine(?WithdrawalRequest $record): string
    {
        if (! $record?->user) {
            return '—';
        }

        $user = $record->user;

        return $user->name.' · '.$user->email.' · '.$user->role;
    }
}
