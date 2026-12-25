<?php

namespace App\Filament\Resources;

use App\Filament\Concerns\HasOptionalFeature;
use App\Filament\Resources\VendorResource\Pages;
use App\Filament\Resources\VendorResource\RelationManagers;
use App\Models\Vendor;
use App\Models\VendorType;
use App\Services\ReputationService;
use App\Support\Finance;
use App\Support\Roles;
use App\Support\VendorAppProfile;
use App\Support\VendorProfile;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Placeholder;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Forms\Components\ToggleButtons;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Tabs;
use Filament\Schemas\Components\Tabs\Tab;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\ImageColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use UnitEnum;

class VendorResource extends Resource
{
    use HasOptionalFeature;

    protected static ?string $model = Vendor::class;

    protected static ?string $featureKey = 'vendors';

    protected static ?string $navigationLabel = 'Vendors';

    protected static ?string $modelLabel = 'vendor';

    protected static ?string $pluralModelLabel = 'vendors';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCamera;

    protected static string|UnitEnum|null $navigationGroup = 'Marketplace';

    protected static ?int $navigationSort = 1;

    protected static ?string $recordTitleAttribute = 'user.name';

    public static function getEloquentQuery(): Builder
    {
        $query = parent::getEloquentQuery()->with(['user', 'portfolios']);
        $user = auth()->user();

        if ($user?->isVendor()) {
            return $query->where('user_id', $user->id);
        }

        return $query;
    }

    public static function canView(Model $record): bool
    {
        $user = auth()->user();

        if ($user?->isStaff()) {
            return static::featureEnabled();
        }

        return $user?->ownsVendor($record instanceof Vendor ? $record : null) ?? false;
    }

    public static function canEdit(Model $record): bool
    {
        return static::canView($record);
    }

    public static function canCreate(): bool
    {
        return static::featureEnabled() && static::staffAllowed();
    }

    public static function canDelete(Model $record): bool
    {
        return auth()->user()?->isAdmin() ?? false;
    }

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Tabs::make('vendor')->tabs([
                Tab::make('Identity')->schema([
                    Placeholder::make('user_account_note')
                        ->label('User account')
                        ->content('A new user account will be created for this vendor.')
                        ->columnSpanFull()
                        ->visible(fn (string $operation): bool => $operation === 'create'),
                    TextInput::make('user_name')->label('Name')->required()->columnSpan(1),
                    TextInput::make('user_email')->label('Email')->email()->required()->columnSpan(1),
                    TextInput::make('user_password')
                        ->label('Password')
                        ->password()
                        ->revealable()
                        ->columnSpan(1)
                        ->required(fn (string $operation): bool => $operation === 'create')
                        ->dehydrated(fn (?string $state): bool => filled($state))
                        ->helperText(fn (string $operation): string => $operation === 'create'
                            ? 'Minimum 8 characters'
                            : 'Leave blank to keep the current password.'),
                    TextInput::make('user_phone')->label('Phone')->tel()->required()->columnSpan(1)->helperText('Egyptian mobile: 010/011/012/015 + 8 digits'),
                    Select::make('vendor_type_id')->label('Vendor type')
                        ->relationship(
                            'vendorType',
                            'name_en',
                            fn ($query) => $query->marketplace()->orderBy('sort_order')->orderBy('name_en'),
                        )
                        ->required()
                        ->live()
                        ->native(false)
                        ->searchable()
                        ->preload()
                        ->helperText('All active vendor types. Choosing a type loads the Type profile tab — the same filter-screen fields clients use in the app.'),
                    TextInput::make('display_name')->label('Display name')->required(),
                    ToggleButtons::make('is_active')
                        ->label('Status')
                        ->boolean('Active', 'Not active')
                        ->colors([
                            true => 'success',
                            false => 'danger',
                        ])
                        ->icons([
                            true => Heroicon::OutlinedCheckCircle,
                            false => Heroicon::OutlinedXCircle,
                        ])
                        ->inline()
                        ->default(true)
                        ->required()
                        ->helperText('Not active hides the vendor from the marketplace. Verified is still required to appear publicly.'),
                    ...VendorProfile::personalFields(),
                    ...VendorProfile::contactFields(),
                    Select::make('city_id')->label('Home governorate')->relationship('city', 'name_en')->searchable()->preload(),
                    TextInput::make('address')->label('Address'),
                    TextInput::make('latitude')->label('Latitude')->numeric(),
                    TextInput::make('longitude')->label('Longitude')->numeric(),
                    Select::make('categories')->label('Services / categories')
                        ->helperText('Used as Shoot type / project type options when booking this vendor.')
                        ->relationship(
                            'categories',
                            'name_en',
                            function ($query, Get $get) {
                                $slug = VendorType::query()->whereKey($get('vendor_type_id'))->value('slug');
                                if (! $slug) {
                                    return $query;
                                }

                                return $query->forVendorType($slug);
                            },
                        )
                        ->multiple()
                        ->preload()
                        ->searchable(),
                    Select::make('filterTags')->label('Filter tags')
                        ->helperText('Optional extra tags. The Type profile tab is the same catalog as the mobile filter screens.')
                        ->relationship(
                            'filterTags',
                            'name_en',
                            function ($query, Get $get) {
                                $slug = VendorType::query()->whereKey($get('vendor_type_id'))->value('slug');
                                if (! $slug) {
                                    return $query;
                                }

                                return $query->where(function ($inner) use ($slug) {
                                    $inner->whereNull('vendor_type_slugs')
                                        ->orWhereJsonLength('vendor_type_slugs', 0)
                                        ->orWhereJsonContains('vendor_type_slugs', $slug);
                                });
                            },
                        )
                        ->multiple()
                        ->preload()
                        ->searchable(),
                    Select::make('badges')->label('Badges')->relationship('badges', 'name_en')->multiple()->preload(),
                ])->columns(2),
                Tab::make('Type profile')
                    ->visible(fn (Get $get, ?Vendor $record = null): bool => ! VendorProfile::isFollowersOnlyType(VendorProfile::slug($get, $record)))
                    ->schema(VendorProfile::typeSections())
                    ->columns(1),
                Tab::make('Previous projects')
                    ->label(fn (Get $get, ?Vendor $record = null): string => VendorProfile::portfolioTabLabel(VendorProfile::slug($get, $record)))
                    ->schema([
                    VendorProfile::projectsRepeater()
                        ->helperText(fn (Get $get, ?Vendor $record = null): string => VendorProfile::usesLocationPortfolio(VendorProfile::slug($get, $record))
                            ? 'Each location appears with its cover. Expand it to view or manage its photos, videos, and details.'
                            : 'Each project appears with its cover. Expand it to view or manage its photos, videos, and details.'),
                ]),
                Tab::make('Calendar')->schema([
                    VendorProfile::weeklyHoursRepeater(),
                ]),
                Tab::make('Pricing')->schema(VendorProfile::pricingFields())->columns(2),
                Tab::make('Bank & payouts')->schema(VendorProfile::bankFields())->columns(2),
                Tab::make('Verification & quality')->schema([
                    Select::make('verification_status')->label('Verification')->options([
                        'pending' => 'Pending',
                        'verified' => 'Verified',
                        'vendor_edit' => 'Vendor edit',
                        'rejected' => 'Rejected',
                    ])->default('pending')->native(false)
                        ->helperText('Pending = new registration. Vendor edit = verified vendor submitted profile changes awaiting approval.'),
                    Textarea::make('verification_notes')->label('Verification notes'),
                    Placeholder::make('pending_edits_diff')
                        ->label('Pending changes')
                        ->content(function (?Vendor $record): string {
                            if (! $record || ! $record->hasPendingEdits()) {
                                return 'No pending profile edits.';
                            }
                            $lines = [];
                            foreach (VendorAppProfile::pendingDiff($record) as $row) {
                                $lines[] = $row['label'].': '.$row['old'].' → '.$row['new'];
                            }

                            return $lines !== [] ? implode("\n", $lines) : 'Pending edits submitted (see media / projects).';
                        })
                        ->helperText('Shown only while status is Vendor edit. Live marketplace still shows the previous verified profile.')
                        ->columnSpanFull()
                        ->visible(fn (?Vendor $record = null): bool => (bool) $record?->hasPendingEdits()),
                    Toggle::make('is_featured')->label('Featured on home'),
                    Toggle::make('accepts_out_of_governorate')->label('Works outside home governorate')
                        ->helperText('If on, a travel fee is added when the booking city is in another governorate.')
                        ->live(),
                    TextInput::make('default_travel_fee')->label('Default transportation fee')->numeric()->prefix(Finance::currency())
                        ->helperText('Used when there is no specific rate for the destination governorate. Set per-governorate rates on the vendor edit page.')
                        ->visible(fn (Get $get): bool => (bool) $get('accepts_out_of_governorate')),
                    TextInput::make('response_minutes')->label('Avg. reply time (minutes)')->numeric(),
                    TextInput::make('booked_sessions')->label('Sessions booked')->numeric()->integer()->minValue(0)
                        ->helperText('Updated by bookings; staff can correct if needed.'),
                    TextInput::make('accepted_sessions')->label('Accepted')->numeric()->integer()->minValue(0),
                    TextInput::make('rejected_sessions')->label('Rejected')->numeric()->integer()->minValue(0),
                    TextInput::make('completed_sessions')->label('Projects completed')->numeric()->integer()->minValue(0)
                        ->helperText('Public profile “Projects Completed”. Auto-increments on delivery; staff can set the real total.'),
                    TextInput::make('assisted_sessions')->label('Assisted projects')->numeric()->integer()->minValue(0)
                        ->helperText('Public profile “Assisted”. Set the real assisted / co-shoot count.'),
                    TextInput::make('failed_sessions')->label('Failed sessions')->numeric()->integer()->minValue(0),
                    TextInput::make('penalty_total')->label('Applied penalties')->numeric()->prefix(Finance::currency()),
                    TextInput::make('rating_avg')->label('Average rating')->numeric()->minValue(0)->maxValue(5)->step(0.01),
                    TextInput::make('rating_count')->label('Review count')->numeric()->integer()->minValue(0),
                    TextInput::make('client_satisfaction')->label('Client satisfaction %')->numeric()->integer()->minValue(0)->maxValue(100)
                        ->helperText('Public profile “Client Satisfaction”. Recalculated from reviews; staff can override.'),
                ])->columns(2),
            ])->columnSpanFull(),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                ImageColumn::make('profile_photo')
                    ->label('Photo')
                    ->circular()
                    ->getStateUsing(fn (Vendor $record): ?string => VendorAppProfile::publicUrl($record->profile_photo)
                        ?: VendorAppProfile::publicUrl($record->user?->avatar))
                    ->url(fn (Vendor $record): ?string => VendorAppProfile::publicUrl($record->profile_photo)
                        ?: VendorAppProfile::publicUrl($record->user?->avatar))
                    ->openUrlInNewTab(),
                ImageColumn::make('cover_image')
                    ->label('Cover')
                    ->square()
                    ->getStateUsing(function (Vendor $record): ?string {
                        $cover = $record->cover_image
                            ?: $record->portfolios->firstWhere('is_cover', true)?->path
                            ?: $record->portfolios->firstWhere('is_featured', true)?->path
                            ?: $record->portfolios->sortBy('sort_order')->first()?->path;

                        return VendorAppProfile::publicUrl(is_string($cover) ? $cover : null);
                    })
                    ->url(function (Vendor $record): ?string {
                        $cover = $record->cover_image
                            ?: $record->portfolios->firstWhere('is_cover', true)?->path
                            ?: $record->portfolios->firstWhere('is_featured', true)?->path
                            ?: $record->portfolios->sortBy('sort_order')->first()?->path;

                        return VendorAppProfile::publicUrl(is_string($cover) ? $cover : null);
                    })
                    ->openUrlInNewTab(),
                TextColumn::make('user.name')->label('Name')->searchable()->sortable()->wrap(),
                TextColumn::make('user.phone')->label('Phone')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('contact_phone')->label('Contact phone')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('wallet_phone')->label('Wallet phone')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('vendorType.name_en')->label('Type')->badge()->color('primary'),
                TextColumn::make('city.name_en')->label('Governorate'),
                TextColumn::make('verification_status')->label('Verification')->badge()->formatStateUsing(fn (string $state): string => match ($state) {
                    'verified' => 'Verified',
                    'vendor_edit' => 'Vendor edit',
                    'rejected' => 'Rejected',
                    default => 'Pending',
                })->color(fn (string $state): string => match ($state) {
                    'verified' => 'success',
                    'vendor_edit' => 'info',
                    'rejected' => 'danger',
                    default => 'warning',
                }),
                TextColumn::make('rating_avg')->label('Rating')->suffix(' ★'),
                TextColumn::make('completed_sessions')->label('Completed'),
                TextColumn::make('failed_sessions')->label('Failed'),
                TextColumn::make('created_at')->label('Date')->dateTime('Y-m-d')->sortable(),
                TextColumn::make('penalty_total')->label('Penalties')->toggleable(),
                IconColumn::make('is_featured')->label('Featured')->boolean(),
                IconColumn::make('is_active')->label('Active')->boolean(),
            ])
            ->filters([
                SelectFilter::make('vendor_type_id')->label('Type')->relationship('vendorType', 'name_en'),
                SelectFilter::make('verification_status')->label('Verification')->options([
                    'pending' => 'Pending',
                    'verified' => 'Verified',
                    'vendor_edit' => 'Vendor edit',
                    'rejected' => 'Rejected',
                ]),
                TernaryFilter::make('is_active')
                    ->label('Status')
                    ->placeholder('All')
                    ->trueLabel('Active')
                    ->falseLabel('Not active'),
            ])
            ->recordActions([
                Action::make('verify')
                    ->label('Verify')
                    ->icon(Heroicon::OutlinedCheckBadge)
                    ->color('success')
                    ->visible(fn (Vendor $record): bool => $record->verification_status === 'pending' && Roles::staffCan(auth()->user(), 'verify_vendors'))
                    ->requiresConfirmation()
                    ->action(function (Vendor $record): void {
                        $record->update(['verification_status' => 'verified']);
                        Notification::make()->title('Vendor verified')->success()->send();
                    }),
                Action::make('approveEdits')
                    ->label('Approve edits')
                    ->icon(Heroicon::OutlinedCheckCircle)
                    ->color('success')
                    ->visible(fn (Vendor $record): bool => $record->verification_status === 'vendor_edit' && Roles::staffCan(auth()->user(), 'verify_vendors'))
                    ->requiresConfirmation()
                    ->modalHeading('Approve pending profile edits')
                    ->modalDescription(fn (Vendor $record): string => collect(VendorAppProfile::pendingDiff($record))
                        ->map(fn (array $row): string => $row['label'].': '.$row['old'].' → '.$row['new'])
                        ->implode("\n") ?: 'Publish the submitted edits to the live marketplace profile.')
                    ->action(function (Vendor $record): void {
                        VendorAppProfile::publishPending($record);
                        Notification::make()->title('Edits approved and published')->success()->send();
                    }),
                Action::make('discardEdits')
                    ->label('Discard edits')
                    ->icon(Heroicon::OutlinedXCircle)
                    ->color('danger')
                    ->visible(fn (Vendor $record): bool => $record->verification_status === 'vendor_edit' && Roles::staffCan(auth()->user(), 'verify_vendors'))
                    ->requiresConfirmation()
                    ->modalHeading('Discard pending edits')
                    ->modalDescription('The live marketplace profile stays as it is. Pending changes are cleared and status returns to Verified.')
                    ->action(function (Vendor $record): void {
                        VendorAppProfile::discardPending($record);
                        Notification::make()->title('Pending edits discarded')->success()->send();
                    }),
                Action::make('toggleActive')
                    ->label(fn (Vendor $record): string => $record->is_active ? 'Set not active' : 'Set active')
                    ->icon(fn (Vendor $record) => $record->is_active ? Heroicon::OutlinedXCircle : Heroicon::OutlinedCheckCircle)
                    ->color(fn (Vendor $record): string => $record->is_active ? 'danger' : 'success')
                    ->requiresConfirmation()
                    ->action(function (Vendor $record): void {
                        $record->update(['is_active' => ! $record->is_active]);
                        Notification::make()
                            ->title($record->is_active ? 'Vendor set to Active' : 'Vendor set to Not active')
                            ->success()
                            ->send();
                    }),
                Action::make('refreshReputation')
                    ->label('Recalculate reputation')
                    ->icon(Heroicon::OutlinedArrowPath)
                    ->action(function (Vendor $record): void {
                        app(ReputationService::class)->refresh($record);
                        Notification::make()->title('Ratings, badges and featured placement recalculated')->success()->send();
                    }),
                EditAction::make(),
                DeleteAction::make(),
            ])
            ->toolbarActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                ]),
            ]);
    }

    public static function getRelations(): array
    {
        return [
            RelationManagers\BookingsRelationManager::class,
            RelationManagers\TravelRatesRelationManager::class,
            RelationManagers\ReviewsRelationManager::class,
            RelationManagers\FavoritesRelationManager::class,
        ];
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListVendors::route('/'),
            'create' => Pages\CreateVendor::route('/create'),
            'edit' => Pages\EditVendor::route('/{record}/edit'),
        ];
    }
}
