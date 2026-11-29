<?php

namespace App\Filament\Resources\VendorResource\Pages;

use App\Filament\Resources\VendorResource;
use App\Support\VendorAppProfile;
use App\Support\VendorProfile;
use App\Support\VendorWeeklyHours;
use Filament\Actions\DeleteAction;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;
use Illuminate\Validation\ValidationException;

class EditVendor extends EditRecord
{
    protected static string $resource = VendorResource::class;

    /**
     * @var array<string, mixed>
     */
    protected array $profileFilters = [];

    /**
     * @var list<array<string, mixed>>
     */
    protected array $projectGroups = [];

    /**
     * @var list<array{weekday?:int,label?:string,open?:bool|string|int,start?:string,end?:string}>
     */
    protected array $weekDays = [];

    protected function getHeaderActions(): array
    {
        return [
            DeleteAction::make(),
        ];
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    protected function mutateFormDataBeforeFill(array $data): array
    {
        $data = array_merge($data, VendorAppProfile::identityMediaForAdminForm($this->record));
        $data['profile_filters'] = VendorProfile::hydrateProfileFilters($this->record);
        $data['project_groups'] = VendorAppProfile::presentProjectsForAdmin($this->record);
        $data['weekDays'] = VendorWeeklyHours::hydrate($this->record->loadMissing('availabilities'));

        return $data;
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    protected function mutateFormDataBeforeSave(array $data): array
    {
        $this->profileFilters = $data['profile_filters'] ?? [];
        $this->projectGroups = is_array($data['project_groups'] ?? null) ? $data['project_groups'] : [];
        $this->weekDays = is_array($data['weekDays'] ?? null) ? $data['weekDays'] : [];
        unset($data['profile_filters'], $data['project_groups'], $data['weekDays']);

        return VendorAppProfile::scrubIdentityMedia($data, $this->record);
    }

    protected function afterSave(): void
    {
        $raw = $this->form->getRawState();
        VendorProfile::syncProfileFilters(
            $this->record,
            is_array($raw['profile_filters'] ?? null) ? $raw['profile_filters'] : $this->profileFilters,
            $this->record->filterTags()->pluck('filter_tags.id')->all(),
        );
        VendorAppProfile::syncAdminProjectGroups(
            $this->record,
            is_array($raw['project_groups'] ?? null) ? $raw['project_groups'] : $this->projectGroups,
        );

        $days = is_array($raw['weekDays'] ?? null) ? $raw['weekDays'] : $this->weekDays;
        try {
            VendorWeeklyHours::publish($this->record->fresh(['availabilities']), $days);
        } catch (ValidationException $e) {
            Notification::make()
                ->title(collect($e->errors())->flatten()->first() ?: 'Check the weekly hours.')
                ->danger()
                ->send();
        }
    }
}
