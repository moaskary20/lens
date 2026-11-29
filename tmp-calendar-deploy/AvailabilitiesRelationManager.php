<?php

namespace App\Filament\Resources\VendorResource\RelationManagers;

use App\Models\VendorAvailability;
use App\Support\VendorProfile;
use Filament\Actions\CreateAction;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Schemas\Schema;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Model;

class AvailabilitiesRelationManager extends RelationManager
{
    protected static string $relationship = 'availabilities';

    protected static ?string $title = 'Published slots';

    public static function getTitle(Model $ownerRecord, string $pageClass): string
    {
        return 'Published slots';
    }

    public function form(Schema $schema): Schema
    {
        return $schema->components([
            DateTimePicker::make('starts_at')->label('Starts')->required(),
            DateTimePicker::make('ends_at')->label('Ends')->required(),
            Select::make('status')->label('Status')->options([
                'open' => 'Open for booking',
                'blocked' => 'Blocked / unavailable',
                'booked' => 'Booked (locked)',
            ])->default('open')->required()
                ->disabled(fn (?VendorAvailability $record): bool => $record?->status === 'booked'),
            Textarea::make('notes')->label('Notes')->columnSpanFull(),
        ]);
    }

    public function table(Table $table): Table
    {
        return $table
            ->recordTitleAttribute('starts_at')
            ->defaultSort('starts_at')
            ->columns([
                TextColumn::make('starts_at')->label('Starts')->dateTime('D Y-m-d H:i')->sortable(),
                TextColumn::make('ends_at')->label('Ends')->dateTime('H:i'),
                TextColumn::make('status')->label('Status')->badge()->formatStateUsing(fn (string $state): string => match ($state) {
                    'open' => 'Open',
                    'booked' => 'Booked',
                    default => 'Blocked',
                })->color(fn (string $state): string => match ($state) {
                    'open' => 'success',
                    'booked' => 'warning',
                    default => 'danger',
                }),
                TextColumn::make('notes')->label('Notes')->limit(40)->toggleable(isToggledHiddenByDefault: true),
            ])
            ->headerActions([
                CreateAction::make()->label('Add one-off slot'),
            ])
            ->recordActions([
                EditAction::make()->visible(fn (VendorAvailability $record): bool => $record->status !== 'booked'),
                DeleteAction::make()->visible(fn (VendorAvailability $record): bool => $record->status !== 'booked'),
            ])
            ->description('Generated from the Calendar tab weekly hours. Booked slots stay locked.');
    }
}
