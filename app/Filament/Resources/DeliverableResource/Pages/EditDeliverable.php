<?php

namespace App\Filament\Resources\DeliverableResource\Pages;

use App\Filament\Resources\DeliverableResource;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditDeliverable extends EditRecord
{
    protected static string $resource = DeliverableResource::class;

    protected function getHeaderActions(): array
    {
        $record = $this->record;
        $actions = [DeleteAction::make()];

        if ($record?->path) {
            $actions[] = Action::make('download')
                ->label('Download')
                ->icon('heroicon-o-arrow-down-tray')
                ->url(asset('storage/'.$record->path))
                ->openUrlInNewTab()
                ->color('primary');
        }

        return $actions;
    }
}
