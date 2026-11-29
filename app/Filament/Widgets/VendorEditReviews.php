<?php

namespace App\Filament\Widgets;

use App\Filament\Resources\VendorResource;
use App\Models\Vendor;
use App\Support\Roles;
use Filament\Actions\Action;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Filament\Widgets\TableWidget;

class VendorEditReviews extends TableWidget
{
    protected static ?int $sort = 4;

    protected int|string|array $columnSpan = 'full';

    public static function canView(): bool
    {
        return Roles::staffCan(auth()->user(), 'verify_vendors');
    }

    public function table(Table $table): Table
    {
        return $table
            ->heading('Vendor edits awaiting review')
            ->query(Vendor::query()->where('verification_status', 'vendor_edit')->latest('pending_submitted_at'))
            ->columns([
                TextColumn::make('display_name')->label('Vendor'),
                TextColumn::make('vendorType.name_en')->label('Type'),
                TextColumn::make('city.name_en')->label('Governorate'),
                TextColumn::make('pending_submitted_at')->label('Submitted')->since(),
            ])
            ->recordActions([
                Action::make('review')->label('Review')->url(fn (Vendor $record): string => VendorResource::getUrl('edit', ['record' => $record])),
            ]);
    }
}
