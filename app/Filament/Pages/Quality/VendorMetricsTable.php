<?php

namespace App\Filament\Pages\Quality;

use App\Filament\Resources\VendorResource;
use App\Models\Vendor;
use App\Models\VendorType;
use App\Support\Finance;
use App\Support\VendorMetrics;
use Filament\Actions\Action;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Filament\Widgets\TableWidget;

class VendorMetricsTable extends TableWidget
{
    protected static ?int $sort = 2;

    protected static bool $isLazy = false;

    protected int|string|array $columnSpan = 'full';

    public ?int $vendorTypeFilter = null;

    public function table(Table $table): Table
    {
        $filterActions = $this->typeFilterActions();

        return $table
            ->headerActions($filterActions)
            ->header(view('filament.pages.quality.vendor-metrics-header', [
                'actions' => $filterActions,
            ]))
            ->query(fn () => Vendor::query()
                ->with(['user', 'vendorType', 'badges'])
                ->when($this->vendorTypeFilter, fn ($query, int $typeId) => $query->where('vendor_type_id', $typeId))
                ->orderByDesc('completed_sessions'))
            ->columns([
                TextColumn::make('user.name')->label('Vendor')->searchable()->sortable()->wrap(),
                TextColumn::make('user.phone')->label('Phone')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('contact_phone')->label('Contact phone')->searchable()->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('vendorType.name_en')->label('Type')->badge(),
                TextColumn::make('booked_sessions')->label('Booked')->sortable(),
                TextColumn::make('completed_sessions')->label('Completed')->sortable(),
                TextColumn::make('completion_rate')->label('Completion')
                    ->state(fn (Vendor $record): string => VendorMetrics::percent(VendorMetrics::completionRate($record))),
                TextColumn::make('accepted_sessions')->label('Accepted')->sortable(),
                TextColumn::make('rejected_sessions')->label('Rejected')->sortable(),
                TextColumn::make('acceptance_rate')->label('Accepted %')
                    ->state(fn (Vendor $record): string => VendorMetrics::percent(VendorMetrics::acceptanceRate($record))),
                TextColumn::make('failed_sessions')->label('Failed')->sortable()
                    ->color(fn (Vendor $record): string => $record->failed_sessions > 0 ? 'danger' : 'gray'),
                TextColumn::make('penalty_total')->label('Penalties')->money(Finance::currency())->sortable(),
                TextColumn::make('rating_avg')->label('Stars')->suffix(' ★')->sortable(),
                TextColumn::make('badges.name_en')->label('Badges')->badge()->separator(','),
                IconColumn::make('is_featured')->label('Featured')->boolean(),
            ])
            ->recordActions([
                Action::make('open')->label('Open vendor')
                    ->url(fn (Vendor $record): string => VendorResource::getUrl('edit', ['record' => $record])),
            ]);
    }

    /**
     * @return array<Action>
     */
    protected function typeFilterActions(): array
    {
        $actions = [
            Action::make('filterAllTypes')
                ->label('All')
                ->color(fn (): string => $this->vendorTypeFilter === null ? 'primary' : 'gray')
                ->button()
                ->outlined(fn (): bool => $this->vendorTypeFilter !== null)
                ->action(fn () => $this->filterByVendorType(null)),
        ];

        foreach (VendorType::query()->orderBy('sort_order')->orderBy('name_en')->get() as $type) {
            $typeId = (int) $type->id;

            $actions[] = Action::make('filterType'.$typeId)
                ->label($type->name_en)
                ->color(fn (): string => $this->vendorTypeFilter === $typeId ? 'primary' : 'gray')
                ->button()
                ->outlined(fn (): bool => $this->vendorTypeFilter !== $typeId)
                ->action(fn () => $this->filterByVendorType($typeId));
        }

        return $actions;
    }

    public function filterByVendorType(?int $typeId): void
    {
        $this->vendorTypeFilter = $typeId;
        $this->resetPage();
        $this->flushCachedTableRecords();
    }
}
